import polars as pl
import pytest
from polars.testing import assert_frame_equal

from zeb.data import CASE, USE_SECTOR, Data, Scenario


def test_cases(data: Data):
    cases = data.cases()

    assert cases.height == data.reference_area.height
    assert cases['sector'].null_count() == 0
    assert set(cases['use']) <= set(USE_SECTOR)


def test_carriers(data: Data):
    # 등유처럼 KEEI 전망이 없는 에너지원은 제외
    assert set(data.carriers().iter_rows()) == {
        ('LNG', 'Direct'),
        ('LPG', 'Direct'),
        ('전력', 'Indirect'),
        ('전력', 'PV'),
        ('지역난방', 'Indirect'),
    }


def test_stock(data: Data):
    for _, stock in data.stock().group_by('sector'):
        i_stock = stock['I_stock'].to_list()
        n_new = stock['n_new'].to_list()

        assert i_stock[0] == 1
        assert n_new[0] == 0
        # n_new(t) = Σ I_stock(s), s <= t-1
        for t in range(1, stock.height):
            assert n_new[t] == pytest.approx(n_new[t - 1] + i_stock[t - 1])


def test_reference_emission_consistent(data: Data):
    """에너지원별 KEEI 전망의 scope별 합이 scope별 KEEI 전망과 같은지."""
    scope = {
        '전력': 'Indirect',
        '지역난방': 'Indirect',
        'LNG': 'Direct',
        'LPG': 'Direct',
    }
    key = ['sector', 'source', 'year']
    aggregated = (
        data.reference_emission_source
        .filter(pl.col('source').is_in(list(scope)))
        .with_columns(pl.col('source').replace_strict(scope))
        .group_by(key)
        .agg(pl.col('energy_demand__kWh', 'emission__MtCO2').sum())
        .sort(key)
    )
    expected = data.reference_emission.select(aggregated.columns).sort(key)

    assert_frame_equal(aggregated, expected, rel_tol=1e-12)


@pytest.fixture
def scenario(tmp_path) -> Scenario:
    path = tmp_path / 'scenario.csv'
    path.write_text(
        'scenario,use,scale,owner,2025,2026\n'
        '기본,상업,A1,공공,ZEB5,ZEB4\n'
        '기본,상업,A2,공공,ZEB5,ZEB5\n'
        '강화,상업,A1,공공,,ZEB3\n',
        encoding='utf-8',
    )
    return Scenario.read(path, pl.String)


def test_scenario_read(scenario: Scenario):
    assert scenario.names() == ['기본', '강화']
    assert scenario.table.columns == ['scenario', *CASE, 'year', 'value']
    assert scenario.table.height == 6


def test_scenario_expand(scenario: Scenario):
    cases = pl.DataFrame({'use': '상업', 'scale': ['A1', 'A2'], 'owner': '공공'})
    expanded = scenario.expand(cases, baseline='기본')

    def value(name: str, scale: str, year: int):
        return expanded.filter(
            pl.col('scenario') == name,
            pl.col('scale') == scale,
            pl.col('year') == year,
        )['value'].item()

    assert expanded.height == 2 * 2 * 2
    # 시나리오에 있는 유형: 빈 값도 그대로 유지
    assert value('강화', 'A1', 2025) is None
    assert value('강화', 'A1', 2026) == 'ZEB3'
    # 시나리오에 없는 유형: 기준 시나리오 값
    assert value('강화', 'A2', 2026) == 'ZEB5'
