"""시나리오별 탄소 배출량 변화 계산 (`reference/Part1.xlsx`의 7_계산, 8_종합 시트)."""

import abc
import functools
from dataclasses import dataclass
from typing import ClassVar

import polars as pl

from zeb.data import CASE, USE_SECTOR, Data

# 누적 계산 단위 (Excel의 `_group`)
GROUP = ['scenario', 'sector', *CASE, 'source', 'scope']

_SCENARIO_INDEX = pl.col('scenario').replace_strict(
    {'기본': 0, '현행': 1}, default=2, return_dtype=pl.Int8
)


# 같은 그룹에서 해당 연도까지의 누적합 (`SUMIFS(..., year, "<="&year)`)
def cumulative(expr: pl.Expr) -> pl.Expr:
    return expr.cum_sum().over(GROUP, order_by='year')


@dataclass(frozen=True)
class Calculation(abc.ABC):
    data: Data
    scenario: pl.DataFrame  # Scenario.expand() 결과

    @abc.abstractmethod
    def calculate(self) -> pl.DataFrame: ...

    # 시나리오, 유형, 에너지원, 연도별 공통 변수
    def frame(self) -> pl.DataFrame:
        const = self.data.const
        stock = self.data.stock()
        keei = self.data.reference_emission_source.select(
            'sector',
            'source',
            'year',
            Q='energy_demand__kWh',
            C_REF='emission__MtCO2',
        )
        years = stock.select('year').unique().filter(pl.col('year') > const.year_ref)
        scenarios = self.scenario.select('scenario').unique(maintain_order=True)

        return (
            scenarios
            .join(self.data.cases(), how='cross')
            .join(self.data.carriers(), how='cross')
            .join(years, how='cross')
            .with_columns(t_p=pl.col('year') - const.n_lag)  # 허가연도
            .join(
                self.scenario.rename({'year': 't_p'}),
                on=['scenario', *CASE, 't_p'],
                how='left',
            )
            .join(keei, on=['sector', 'source', 'year'], how='left')
            .join(stock, on=['sector', 'year'], how='left')
            .join(
                stock.select(
                    'sector',
                    year=pl.col('year') + 1,
                    **{'I_stock(t-1)': 'I_stock'},
                ),
                on=['sector', 'year'],
                how='inner',  # 전년도 재고지수가 있는 연도만
            )
            .rename({'n_new': 'n_new(t)'})
            .with_columns(
                pl.col('Q', 'C_REF').fill_null(0),
                d=pl
                .when(pl.col('scope') == 'PV')
                .then(const.r_deg_pv)
                .otherwise(const.r_deg_bldg),
                _k=pl.col('year') - const.year_ref,
            )
        )

    # 유형, 등급별 배출량 변화율 R_grade
    def change_rate(self, baseline: str) -> pl.DataFrame:
        return (
            (self.data)
            .emission_change.filter(
                pl.col('variable') == 'emission',
                pl.col('grade.baseline') == baseline,
            )
            .select(*CASE, 'grade', 'source', 'scope', R_grade='change_rate')
        )


class NewBuild(Calculation):
    """신축 (7_계산_신축)."""

    def calculate(self) -> pl.DataFrame:
        eco = self.data.emission_change
        e_base = eco.filter(
            pl.col('grade') == 'Base',
            pl.col('variable') == 'delivered',
            pl.col('grade.baseline') == 'Base',
        ).select(*CASE, 'source', 'scope', e_base='value.baseline.source')
        area = self.data.reference_area.rename({'area__m2': 'A_new'})
        growth = (1 + pl.col('d')) ** pl.col('_k')

        return (
            self
            .frame()
            .with_columns(grade=pl.col('value').fill_null('Base'))  # 의무 등급
            .drop('value')
            .join(e_base, on=[*CASE, 'source', 'scope'], how='left')
            .join(area, on=CASE, how='left')
            .join(
                self.change_rate('Base'),
                on=[*CASE, 'grade', 'source', 'scope'],
                how='left',
            )
            .with_columns(pl.col('e_base', 'R_grade').fill_null(0))
            .with_columns(
                # 연간 신축 수요 비중
                q_new=pl.col('A_new') * pl.col('e_base') / pl.col('Q'),
                _W=pl.col('I_stock(t-1)') * pl.col('R_grade') / growth,
            )
            .with_columns(_S=growth * cumulative(pl.col('_W')))
            .with_columns(R_avg=pl.col('_S') / pl.col('n_new(t)'))
            .with_columns(
                # = 1000 * C_REF * n_new(t) * q_new * R_avg
                ΔC=1000 * pl.col('C_REF') * pl.col('q_new') * pl.col('_S')
            )
            .sort(_SCENARIO_INDEX, *GROUP[:-2], 'year', *GROUP[-2:])
        )


class Retrofit(Calculation):
    """개수 (7_계산_개수)."""

    # 세부 유형별 노후 건축물 비율 (5_노후물량), 개수 대상 건물 연수 n_aged 기준
    # r_aged(b) = r_aged * r(b) * w_use
    #   r(b): 용도 내 유형별 신축면적 비중
    #   w_use: 부문 내 용도별 신축면적 비중
    def aged(self) -> pl.DataFrame:
        stock = self.data.aged_stock.filter(pl.col('n_aged') == self.data.const.n_aged)
        if stock.is_empty():
            options = self.data.aged_stock['n_aged'].unique().sort().to_list()
            msg = (
                '노후 건축물 자료에 '
                f'n_aged={self.data.const.n_aged}이 없습니다 (가능: {options}).'
            )
            raise ValueError(msg)

        area = pl.col('area__m2')
        share = (
            (self.data)
            .reference_area.with_columns(
                sector=pl.col('use').replace_strict(USE_SECTOR)
            )
            .select(
                *CASE,
                r_b=area / area.sum().over('use'),
                w_use=area.sum().over('use') / area.sum().over('sector'),
            )
        )
        return stock.join(share, on=CASE, how='inner').select(
            *CASE,
            'r_regulated',
            'k_aged',
            'r_demo',
            r_aged=pl.col('r_aged') * pl.col('r_b') * pl.col('w_use'),
        )

    def calculate(self) -> pl.DataFrame:
        survival = (1 - pl.col('r_demo')) ** pl.col('_k')
        growth = (1 + pl.col('d')) ** pl.col('_k')
        retrofit = pl.col('r_retrofit') * pl.col('r_aged') * pl.col('I_stock(t-1)')

        return (
            self
            .frame()
            .rename({'value': 'r_retrofit'})
            .with_columns(
                pl.col('r_retrofit').fill_null(0),
                grade=pl.lit(self.data.const.grade_retrofit),  # 개수 후 등급
            )
            .join(self.aged(), on=CASE, how='left')
            .join(
                self.change_rate('Existing'),
                on=[*CASE, 'grade', 'source', 'scope'],
                how='left',
            )
            .with_columns(pl.col('R_grade').fill_null(0))
            .with_columns(
                (retrofit / survival).alias('_U'),
                (retrofit * pl.col('R_grade') / (survival * growth)).alias('_W'),
            )
            .with_columns(
                pl.col('I_stock').alias('I_stock(t)'),
                **{'r_retrofit,cum': survival * cumulative(pl.col('_U'))},
            )
            .with_columns((survival * growth * cumulative(pl.col('_W'))).alias('_S'))
            .with_columns(
                # 누적 개수 비율이 0이면 0 (`IFERROR(..., 0)`)
                pl
                .when(pl.col('r_retrofit,cum') == 0)
                .then(0.0)
                .otherwise(pl.col('_S') / pl.col('r_retrofit,cum'))
                .alias('R_retrofit,avg')
            )
            .with_columns(
                # = 1000 * C_REF * k_aged * r_regulated
                #   * r_retrofit,cum * R_retrofit,avg
                (
                    1000
                    * pl.col('C_REF')
                    * pl.col('k_aged')
                    * pl.col('r_regulated')
                    * pl.col('_S')
                ).alias('ΔC')
            )
            .drop('I_stock', 'n_new(t)')
            .sort(_SCENARIO_INDEX, *GROUP[:-2], 'year', *GROUP[-2:])
        )


@dataclass(frozen=True)
class Summary:
    """
    액션(신축, 개수), 시나리오, 부문, scope, 연도별 종합 (8_종합). 단위: ktCO2.

    신축과 개수는 서로 영향을 주지 않으므로 각각 기준 시나리오 대비 변화량을
    계산하고, 조합은 `combine()`으로 합산한다.
    """

    new: pl.DataFrame
    retrofit: pl.DataFrame
    reference_emission: pl.DataFrame
    baseline: str = '기본'

    ACTIONS: ClassVar[tuple[str, ...]] = ('new', 'retrofit')
    KEY: ClassVar[tuple[str, ...]] = ('action', 'scenario', 'sector', 'scope', 'year')
    _KEY: ClassVar[tuple[str, ...]] = ('sector', 'scope', 'year')  # 시나리오 내 키

    # 기준 시나리오 대비 변화량, KEEI 전망 대비 변화율
    _DELTA: ClassVar[pl.Expr] = pl.col('ΔC').sub(pl.col('ΔC_base')).alias('ΔC-ΔC_base')
    _RELATIVE: ClassVar[pl.Expr] = (
        pl.col('ΔC').truediv(pl.col('C_REF,sector')).alias('ΔC/C_REF')
    )

    # 부문별 KEEI 전망 배출량 [ktCO2]
    def _reference(self) -> pl.DataFrame:
        return (
            (self.reference_emission)
            .group_by('sector', 'year')
            .agg((1000 * pl.col('emission__MtCO2').sum()).alias('C_REF,sector'))
        )

    # 한 액션의 시나리오별 배출량 변화량과 기준 시나리오 값
    def _action(self, action: str, df: pl.DataFrame) -> pl.DataFrame:
        total = df.group_by('scenario', *self._KEY).agg(pl.col('ΔC').sum())
        base = (
            (total)
            .filter(pl.col('scenario') == self.baseline)
            .select(*self._KEY, pl.col('ΔC').alias('ΔC_base'))
        )
        order = df['scenario'].unique(maintain_order=True).to_list()

        return (
            total
            .join(base, on=self._KEY, how='left')
            .select(pl.lit(action).alias('action'), pl.all())
            .sort(pl.col('scenario').cast(pl.Enum(order)), *self._KEY)
            .with_columns(pl.col('scenario').cast(pl.String))
        )

    @functools.cached_property
    def summary(self) -> pl.DataFrame:
        return (
            pl
            .concat([
                self._action('new', self.new),
                self._action('retrofit', self.retrofit),
            ])
            .join(self._reference(), on=['sector', 'year'], how='left')
            .with_columns(self._DELTA, self._RELATIVE)
        )

    def by_sector(self):
        return (
            self.summary
            .rename({'C_REF,sector': 'C_REF'})
            .group_by(
                'action', 'scenario', 'sector', 'year', 'C_REF', maintain_order=True
            )
            .agg(pl.sum('ΔC', 'ΔC_base'))
            .with_columns(
                self._DELTA,
                (pl.col('C_REF') + pl.col('ΔC') - pl.col('ΔC_base')).alias('C'),
            )
        )

    def combine(self, new: str, retrofit: str, name: str | None = None) -> pl.DataFrame:
        """신축, 개수 시나리오 조합의 종합 (Excel 8_종합 형식).

        Parameters
        ----------
        new
            신축 시나리오 이름.
        retrofit
            개수 시나리오 이름.
        name
            조합 시나리오 이름. 기본값은 `{new}+{retrofit}`.

        Returns
        -------
        pl.DataFrame
        """

        def select(action: str, scenario: str) -> pl.DataFrame:
            df = self.summary.filter(
                pl.col('action') == action, pl.col('scenario') == scenario
            )
            if df.is_empty():
                msg = f'{action} 시나리오 "{scenario}"가 없습니다.'
                raise ValueError(msg)

            return df.select(
                *self._KEY,
                pl.col('ΔC').alias(f'ΔC_{action}'),
                pl.col('ΔC_base').alias(f'ΔC_base,{action}'),
            )

        return (
            select('new', new)
            .join(select('retrofit', retrofit), on=self._KEY, how='full', coalesce=True)
            .fill_null(0)
            .join(self._reference(), on=['sector', 'year'], how='left')
            .select(
                pl.lit(name or f'{new}+{retrofit}').alias('scenario'),
                *self._KEY,
                'ΔC_new',
                'ΔC_retrofit',
                (pl.col('ΔC_new') + pl.col('ΔC_retrofit')).alias('ΔC'),
                (pl.col('ΔC_base,new') + pl.col('ΔC_base,retrofit')).alias('ΔC_base'),
                'C_REF,sector',
            )
            .with_columns(self._DELTA, self._RELATIVE)
            .sort(self._KEY)
        )
