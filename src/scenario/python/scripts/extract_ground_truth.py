"""`reference/Part1.xlsx`에서 테스트용 ground truth 추출.

Excel의 상수, 시나리오와 계산 결과(저장된 값)를 `data/ground_truth`에 저장한다.

    uv run python python/scripts/extract_ground_truth.py
"""

from dataclasses import dataclass
from pathlib import Path

import cyclopts
import polars as pl

from zeb.data import CASE

ROOT = Path(__file__).parents[2]

app = cyclopts.App(help=__doc__)

# 비교할 열 (Python 결과와 같은 이름)
KEY = ['scenario', 'sector', *CASE, 'source', 'scope', 'year']
NEW = [
    't_p', 'grade', 'Q', 'C_REF', 'e_base', 'A_new', 'q_new', 'R_grade',
    'I_stock(t-1)', 'n_new(t)', 'd', '_k', '_W', '_S', 'R_avg', 'ΔC',
]  # fmt: skip
RETROFIT = [
    't_p', 'r_retrofit', 'grade', 'r_aged', 'r_regulated', 'k_aged', 'r_demo',
    'C_REF', 'R_grade', 'I_stock(t-1)', 'I_stock(t)', 'd', '_k', '_U',
    'r_retrofit,cum', '_W', '_S', 'R_retrofit,avg', 'ΔC',
]  # fmt: skip
SUMMARY_KEY = ['scenario', 'sector', 'scope', 'year']
SUMMARY = [
    'ΔC_new', 'ΔC_retrofit', 'ΔC', 'ΔC_base', 'C_REF,sector', 'ΔC-ΔC_base', 'ΔC/C_REF',
]  # fmt: skip


def toml_value(value: str) -> str:
    for cast in (int, float):
        try:
            return str(cast(value))
        except ValueError:
            pass

    return f'"{value}"'


@dataclass(frozen=True)
class Workbook:
    path: Path

    def sheet(self, name: str, header_row: int, **kwargs) -> pl.DataFrame:
        return pl.read_excel(
            self.path,
            sheet_name=name,
            read_options={'header_row': header_row},
            **kwargs,
        )

    # 유형 `use-scale-owner` 열을 분리
    @staticmethod
    def split_case(df: pl.DataFrame, column: str) -> pl.DataFrame:
        return df.with_columns(
            pl.col(column).str.split('-').list.to_struct(fields=list(CASE))
        ).unnest(column)

    # 2_상수 -> constant.toml
    def constant(self) -> str:
        names = [
            'r_deg_bldg',
            'r_deg_pv',
            'n_lag',
            'year_ref',
            'grade_retrofit',
            'n_aged',
        ]
        values = self.sheet('2_상수', 1, infer_schema_length=0)['값'].to_list()
        return ''.join(
            f'{n} = {toml_value(v)}\n' for n, v in zip(names, values, strict=True)
        )

    # 1_시나리오_신축, 1_시나리오_개수 -> data/scenario_*.csv와 같은 형식
    # (Excel은 신축, 개수를 같은 시나리오 이름으로 함께 설정)
    def scenario(self, name: str) -> pl.DataFrame:
        df = (
            self
            .sheet(name, 1, infer_schema_length=0)
            .drop('_case')
            .rename({'시나리오': 'scenario'})
        )
        return self.split_case(df, '유형').select(
            'scenario', *CASE, pl.exclude('scenario', *CASE)
        )

    # 5_노후물량 -> config/aged_stock.csv와 같은 형식 (n_aged 옵션별)
    def aged_stock(self) -> pl.DataFrame:
        return (
            self
            .sheet('5_노후물량', 2)
            .rename({'purpose': 'use'})
            .select(*CASE, 'n_aged', 'r_aged', 'r_regulated', 'k_aged', 'r_demo')
        )

    # 7_계산_신축, 7_계산_개수
    def calculation(self, name: str, columns: list[str]) -> pl.DataFrame:
        return (
            self
            .split_case(self.sheet(name, 2), 'case')
            .rename({'f': 'source'})
            .select(*KEY, *columns)
            .sort(KEY)
        )

    # 8_종합
    def summary(self) -> pl.DataFrame:
        return (
            self
            .sheet('8_종합', 2)
            .rename({'t': 'year', 'C_REF': 'C_REF,sector'})
            .select(*SUMMARY_KEY, *SUMMARY)
            .sort(SUMMARY_KEY)
        )


@app.default
def extract(
    excel: Path = ROOT / 'reference/Part1.xlsx',
    output: Path = ROOT / 'data/ground_truth',
):
    """Excel 계산 기준을 CSV, TOML로 저장.

    Parameters
    ----------
    excel
        Excel 계산 기준 파일.
    output
        저장 폴더.
    """
    wb = Workbook(excel)
    output.mkdir(parents=True, exist_ok=True)

    (output / 'constant.toml').write_text(wb.constant(), 'utf-8')
    tables = {
        output / 'scenario_grade.csv': wb.scenario('1_시나리오_신축'),
        output / 'scenario_retrofit.csv': wb.scenario('1_시나리오_개수'),
        output / 'aged_stock.csv': wb.aged_stock(),
        output / 'new.csv': wb.calculation('7_계산_신축', NEW),
        output / 'retrofit.csv': wb.calculation('7_계산_개수', RETROFIT),
        output / 'summary.csv': wb.summary(),
    }
    for path, df in tables.items():
        df.write_csv(path, include_bom=True)
        print(f'{path}: {df.shape}')


if __name__ == '__main__':
    app()
