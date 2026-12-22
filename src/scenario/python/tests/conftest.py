import dataclasses
from dataclasses import dataclass
from pathlib import Path
from typing import ClassVar

import polars as pl
import pytest

from zeb.data import Constant, Data, Scenario

ROOT = Path(__file__).parents[2]


@pytest.fixture(scope='session', autouse=True)  # ruff: ignore[pytest-fixture-autouse]
def _root():
    # config 기본 경로가 저장소 루트 기준
    with pytest.MonkeyPatch.context() as mp:
        mp.chdir(ROOT)
        yield


@dataclass(frozen=True)
class GroundTruth:
    """Excel(`reference/Part1.xlsx`) 계산 기준.

    `python/scripts/extract_ground_truth.py`로 추출.
    """

    path: Path = ROOT / 'data/ground_truth'

    # Excel은 신축, 개수를 같은 시나리오 이름(기본, 강화1)으로 함께 설정
    SCENARIOS: ClassVar = ('기본', '강화1')

    def constant(self) -> Constant:
        return Constant.read(self.path / 'constant.toml')

    # 5_노후물량 (n_aged 옵션별)
    def aged_stock(self) -> pl.DataFrame:
        return pl.read_csv(self.path / 'aged_stock.csv')

    # Excel 상수, 노후 건축물 자료를 적용한 Data
    def data(self, data: Data, **const) -> Data:
        return dataclasses.replace(
            data,
            const=dataclasses.replace(self.constant(), **const),
            aged_stock=self.aged_stock(),
        )

    # grade, retrofit
    def scenario(self, kind: str, dtype: type[pl.DataType]) -> Scenario:
        return Scenario.read(self.path / f'scenario_{kind}.csv', dtype)

    # new, retrofit, summary
    def result(self, name: str) -> pl.DataFrame:
        return pl.read_csv(self.path / f'{name}.csv', infer_schema_length=None)


@pytest.fixture(scope='session')
def truth() -> GroundTruth:
    return GroundTruth()


@pytest.fixture(scope='session')
def data() -> Data:
    return Data.read()
