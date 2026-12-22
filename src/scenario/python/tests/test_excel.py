"""Excel 계산 기준(`data/ground_truth`)과 비교."""

import dataclasses

import polars as pl
import pytest
from polars.testing import assert_frame_equal
lazy from conftest import GroundTruth  # ty: ignore[import-not-found]

from zeb.model import GROUP, NewBuild, Retrofit, Summary
lazy from zeb.data import Data

BASELINE = '기본'
KEY = [*GROUP, 'year']
SUMMARY_KEY = ['scenario', 'sector', 'scope', 'year']


@dataclasses.dataclass(frozen=True)
class Result:
    new: pl.DataFrame
    retrofit: pl.DataFrame
    summary: pl.DataFrame  # Excel 8_종합 형식 (같은 이름의 신축, 개수 시나리오 조합)

    @classmethod
    def calculate(cls, data: Data, truth: GroundTruth):
        cases = data.cases()
        grade = truth.scenario('grade', pl.String).expand(cases, BASELINE)
        retrofit = truth.scenario('retrofit', pl.Float64).expand(cases, BASELINE)

        new = NewBuild(data, grade).calculate()
        ret = Retrofit(data, retrofit).calculate()
        summary = Summary(new, ret, data.reference_emission, BASELINE)
        combined = pl.concat([summary.combine(s, s, name=s) for s in truth.SCENARIOS])
        return cls(new, ret, combined)


@pytest.fixture(scope='module')
def result(data: Data, truth: GroundTruth) -> Result:
    # Excel과 같은 상수, 노후 건축물 자료
    return Result.calculate(truth.data(data), truth)


def assert_equal(actual: pl.DataFrame, expected: pl.DataFrame, key, columns=None):
    columns = columns or [c for c in expected.columns if c not in key]
    assert actual.height == expected.height
    assert_frame_equal(
        actual.select(*key, *columns).sort(key),
        expected.select(*key, *columns).sort(key),
        check_dtypes=False,
        rel_tol=1e-9,
        abs_tol=1e-12,
    )


def test_constant(data: Data, truth: GroundTruth):
    const = truth.constant()
    assert dataclasses.replace(const, year_ref=data.const.year_ref) == data.const


def test_aged_stock(data: Data, truth: GroundTruth):
    """config의 노후 건축물 자료가 Excel과 같은지 (n_aged 옵션 포함)."""
    expected = truth.aged_stock()
    assert_frame_equal(
        data.aged_stock.sort(expected.columns),
        expected.sort(expected.columns),
        check_dtypes=False,
    )


@pytest.mark.parametrize('name', ['new', 'retrofit'])
def test_calculation(result: Result, truth: GroundTruth, name: str):
    assert_equal(getattr(result, name), truth.result(name), KEY)


def test_summary(result: Result, truth: GroundTruth):
    assert_equal(result.summary, truth.result('summary'), SUMMARY_KEY)


def test_year_ref_invariant(data: Data, truth: GroundTruth):
    """KEEI 기준 연도(`year_ref`)는 중간 변수만 바꾸고 배출량 변화량은 그대로."""
    result = Result.calculate(truth.data(data, year_ref=2000), truth)

    assert_equal(result.new, truth.result('new'), KEY, ['ΔC'])
    assert_equal(result.retrofit, truth.result('retrofit'), KEY, ['ΔC'])
    assert_equal(result.summary, truth.result('summary'), SUMMARY_KEY)


def test_baseline_fallback(data: Data, truth: GroundTruth, result: Result):
    """시나리오에서 빠진 유형은 기준 시나리오 값을 따름."""
    scenario = truth.scenario('grade', pl.String)
    reduced = dataclasses.replace(
        scenario,
        table=scenario.table.filter(
            (pl.col('scenario') == BASELINE) | (pl.col('owner') == '민간')
        ),
    )
    new = NewBuild(
        truth.data(data),
        reduced.expand(data.cases(), BASELINE),
    ).calculate()

    def public(df: pl.DataFrame, name: str):
        return (
            df
            .filter(pl.col('scenario') == name, pl.col('owner') == '공공')
            .drop('scenario')
            .sort(KEY[1:])
        )

    assert_frame_equal(public(new, '강화1'), public(result.new, BASELINE))
    # 강화1의 민간 유형은 원래 시나리오 그대로
    assert_frame_equal(
        new.filter(pl.col('owner') == '민간').sort(KEY),
        result.new.filter(pl.col('owner') == '민간').sort(KEY),
    )


@pytest.mark.parametrize('n_aged', [15, 30])
def test_n_aged(data: Data, truth: GroundTruth, n_aged: int):
    """개수 대상 건물 연수별 노후 건축물 비율."""
    cases = data.cases()
    scenario = truth.scenario('retrofit', pl.Float64).expand(cases, BASELINE)
    aged = Retrofit(truth.data(data, n_aged=n_aged), scenario).aged()

    stock = truth.aged_stock().filter(pl.col('n_aged') == n_aged)
    assert aged.height == cases.height
    # r_aged(b) = r_aged * (유형 신축면적 / 부문 신축면적) <= r_aged
    assert (aged['r_aged'] > 0).all()
    assert aged['r_aged'].max() <= stock['r_aged'].max()


def test_n_aged_unknown(data: Data, truth: GroundTruth):
    scenario = truth.scenario('retrofit', pl.Float64).expand(data.cases(), BASELINE)
    with pytest.raises(ValueError, match='n_aged=20'):
        Retrofit(truth.data(data, n_aged=20), scenario).aged()
