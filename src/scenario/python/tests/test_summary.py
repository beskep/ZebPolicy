"""신축, 개수 시나리오를 따로 설정한 경우의 종합 (`data/scenario_*.csv`)."""

from pathlib import Path

import polars as pl
import pytest
from polars.testing import assert_series_equal

from zeb.data import Data, Scenario
from zeb.model import NewBuild, Retrofit, Summary

BASELINE = '기본'


@pytest.fixture(scope='module')
def summary(data: Data) -> Summary:
    cases = data.cases()
    grade = Scenario.read(Path('data/scenario_grade.csv'), pl.String)
    retrofit = Scenario.read(Path('data/scenario_retrofit.csv'), pl.Float64)

    return Summary(
        NewBuild(data, grade.expand(cases, BASELINE)).calculate(),
        Retrofit(data, retrofit.expand(cases, BASELINE)).calculate(),
        data.reference_emission,
        BASELINE,
    )


def test_action(summary: Summary):
    df = summary.summary
    scenarios = {action: set(g['scenario']) for (action,), g in df.group_by('action')}

    assert set(scenarios) == set(Summary.ACTIONS)
    assert all(BASELINE in s for s in scenarios.values())
    assert summary.summary.select(Summary.KEY).is_unique().all()
    # 액션별 기준 시나리오의 변화량은 0
    base = summary.summary.filter(pl.col('scenario') == BASELINE)
    assert base['ΔC-ΔC_base'].abs().max() == 0


def test_combine(summary: Summary):
    combined = summary.combine('신축1', '기존1')
    key = ['sector', 'scope', 'year']

    def part(action: str, scenario: str) -> pl.DataFrame:
        return (
            (summary)
            .summary.filter(pl.col('action') == action, pl.col('scenario') == scenario)
            .sort(key)
        )

    new, retrofit = part('new', '신축1'), part('retrofit', '기존1')

    assert combined['scenario'].unique().to_list() == ['신축1+기존1']
    assert combined.height == new.height
    for column in ['ΔC', 'ΔC-ΔC_base', 'ΔC/C_REF']:
        assert_series_equal(
            combined.sort(key)[column],
            new[column] + retrofit[column],
            check_names=False,
        )


def test_combine_unknown(summary: Summary):
    # 신축, 개수 시나리오 이름이 바뀐 경우
    with pytest.raises(ValueError, match='기존1'):
        summary.combine('기존1', '신축1')
