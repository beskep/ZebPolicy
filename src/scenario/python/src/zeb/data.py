import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Literal

import polars as pl

Sector = Literal['주거', '비주거']

CASE = ('use', 'scale', 'owner')
USE_SECTOR: dict[str, Sector] = {
    '공동주택': '주거',
    '단독주택': '주거',
    '상업': '비주거',
    '교육사회': '비주거',
    '기타': '비주거',
}


@dataclass(frozen=True)
class Constant:
    r_deg_bldg: float  # 건물 성능 저하율
    r_deg_pv: float  # PV 성능 저하율
    n_lag: int  # 허가-준공 시차
    year_ref: int  # KEEI 기준 연도
    n_aged: int  # 개수 대상 건물 연수 (aged_stock의 n_aged 중 선택)
    grade_retrofit: str  # 개수 후 등급

    @classmethod
    def read(cls, path: Path):
        return cls(**tomllib.loads(path.read_text('utf-8')))


@dataclass(frozen=True)
class ConfigPaths:
    """상수 데이터 경로."""

    constant: Path = Path('config/constant.toml')
    emission_change: Path = Path('config/emission_change.csv')
    reference_area: Path = Path('config/reference_area.csv')
    reference_emission: Path = Path('config/reference_emission.csv')
    reference_emission_source: Path = Path('config/reference_emission_source.csv')
    reference_growth: Path = Path('config/reference_growth.csv')
    aged_stock: Path = Path('config/aged_stock.csv')


@dataclass(frozen=True)
class Data:
    const: Constant
    emission_change: pl.DataFrame  # ECO2 결과 (6_ECO2결과)
    reference_area: pl.DataFrame  # 기준 신축 면적 (4_신축물량)
    reference_emission: pl.DataFrame  # KEEI 전망, scope별 (8_종합)
    reference_emission_source: pl.DataFrame  # KEEI 전망, 에너지원별 (3_KEEI)
    reference_growth: pl.DataFrame  # KEEI 성장 (3_KEEI)
    aged_stock: pl.DataFrame  # 노후 건축물 (5_노후물량)

    @classmethod
    def read(cls, paths: ConfigPaths | None = None):
        paths = paths or ConfigPaths()
        return cls(
            const=Constant.read(paths.constant),
            emission_change=pl.read_csv(paths.emission_change).rename({
                'purpose': 'use'
            }),
            reference_area=pl.read_csv(paths.reference_area),
            reference_emission=pl.read_csv(paths.reference_emission),
            reference_emission_source=pl.read_csv(paths.reference_emission_source),
            reference_growth=pl.read_csv(paths.reference_growth),
            aged_stock=pl.read_csv(paths.aged_stock),
        )

    # 계산 대상 유형 (use, scale, owner, sector)
    def cases(self) -> pl.DataFrame:
        return self.reference_area.select(*CASE).with_columns(
            sector=pl.col('use').replace_strict(USE_SECTOR)
        )

    # 계산 대상 (source, scope): KEEI 전망이 있는 에너지원만
    def carriers(self) -> pl.DataFrame:
        sources = self.reference_emission_source['source'].unique().implode()
        return (
            self.emission_change
            .select('source', 'scope')
            .unique()
            .filter(pl.col('source').is_in(sources))
        )

    # 재고지수 I_stock과 누적 신축연수 n_new (sector, year)
    def stock(self) -> pl.DataFrame:
        return (
            self.reference_growth
            .sort('sector', 'year')
            .with_columns(
                I_stock=pl.col('value') / pl.col('value').first().over('sector')
            )
            .with_columns(
                n_new=(pl.col('I_stock').cum_sum() - pl.col('I_stock')).over('sector')
            )
            .select('sector', 'year', 'I_stock', 'n_new')
        )


@dataclass(frozen=True)
class Scenario:
    """연도별 시나리오 표 (1_시나리오_신축, 1_시나리오_개수).

    시나리오에 없는 유형은 기준 시나리오(baseline)의 값을 따른다.
    """

    table: pl.DataFrame  # scenario, use, scale, owner, year, value

    @classmethod
    def read(cls, path: Path, dtype: type[pl.DataType]):
        table = (
            pl
            .read_csv(path, infer_schema=False)
            .unpivot(
                index=['scenario', *CASE],
                variable_name='year',
                value_name='value',
            )
            .with_columns(
                pl.col('year').cast(pl.Int64),
                pl.col('value').cast(dtype),
            )
        )
        return cls(table)

    def names(self) -> list[str]:
        return self.table['scenario'].unique(maintain_order=True).to_list()

    # 모든 시나리오, 유형, 연도로 확장 (누락된 유형은 baseline 값 사용)
    def expand(self, cases: pl.DataFrame, baseline: str) -> pl.DataFrame:
        key = ['scenario', *CASE]
        full = pl.DataFrame({'scenario': self.names()}).join(
            cases.select(*CASE), how='cross'
        )

        listed = full.join(self.table, on=key, how='inner')

        base = self.table.filter(pl.col('scenario') == baseline).drop('scenario')
        missing = full.join(self.table, on=key, how='anti').join(
            base, on=CASE, how='left'
        )

        return pl.concat([listed, missing.select(listed.columns)])
