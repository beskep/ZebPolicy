from dataclasses import dataclass
from pathlib import Path

import cyclopts
import polars as pl

from zeb.data import ConfigPaths, Data, Scenario
from zeb.model import NewBuild, Retrofit, Summary
from zeb.plot import EmissionPlot

app = cyclopts.App(
    help='ZEB 시나리오별 온실가스 배출량 변화 추정.',
    result_action='print_non_int_return_int_as_exit_code',
)


@cyclopts.Parameter(name='*')
@dataclass(frozen=True)
class _Paths:
    grade: Path = Path('data/scenario_grade.csv')
    """신축 의무 등급 시나리오 CSV."""

    retrofit: Path = Path('data/scenario_retrofit.csv')
    """연간 개수 비율 시나리오 CSV."""

    output: Path = Path('output')
    """결과 저장 폴더."""


@cyclopts.Parameter(group='Config')
@dataclass(frozen=True)
class _ConfigPaths(ConfigPaths):
    pass


_PATHS = _Paths()
_CONF_PATHS = _ConfigPaths()


@app.default
def run(
    paths: _Paths = _PATHS,
    *,
    parquet: bool = False,
    baseline: str = '기본',
    config: _ConfigPaths = _CONF_PATHS,
):
    """신축·개수 시나리오별 배출량 변화(ktCO2)를 각각 계산해 CSV로 저장.

    신축과 개수는 서로 영향을 주지 않으므로 시나리오를 따로 설정하고,
    조합은 `Summary.combine()`으로 합산한다.

    Parameters
    ----------
    paths
        입출력 경로.
    parquet
        결과 parquet 형식 저장 여부.
    baseline
        기준 시나리오. 두 시나리오 CSV에 모두 있어야 하며,
        시나리오에 없는 유형은 이 시나리오의 값을 따른다.

    Returns
    -------
    pl.DataFrame
    """
    data = Data.read(config)
    cases = data.cases()

    new = NewBuild(
        data, Scenario.read(paths.grade, pl.String).expand(cases, baseline)
    ).calculate()
    ret = Retrofit(
        data, Scenario.read(paths.retrofit, pl.Float64).expand(cases, baseline)
    ).calculate()

    summary = Summary(new, ret, data.reference_emission, baseline)

    paths.output.mkdir(parents=True, exist_ok=True)
    for name, df in [
        ('new', new),
        ('retrofit', ret),
        ('summary', summary.summary),
        ('summary_sector', summary.by_sector()),
    ]:
        df.write_csv(paths.output / f'{name}.csv', include_bom=True)
        if parquet:
            df.write_parquet(paths.output / f'{name}.parquet')

    for (action,), df in summary.summary.group_by('action', maintain_order=True):
        EmissionPlot(df, paths.output, action=str(action))()

    # 연도별 합계, 열: `{action}/{scenario}`
    wide = (
        summary.summary
        .with_columns(pl.format('{}/{}', 'action', 'scenario').alias('scenario'))
        .pivot('scenario', index='year', values='ΔC', aggregate_function='sum')
        .sort('year')
    )
    wide.write_csv(paths.output / 'wide.csv', include_bom=True)

    print(f'연도별 배출량 변화 ΔC [ktCO2], 결과: {paths.output.resolve()}')
    return wide


if __name__ == '__main__':
    app()
