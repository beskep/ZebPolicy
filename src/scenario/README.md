# ZEB Scenario

`reference/Part1.xlsx`의 시나리오별 탄소 배출량 변화 계산(신축, 개수, 종합)을 Python CLI로 옮긴 것.

## 사용법

```sh
uv run zeb --output output
```

- `GRADE`: 연도별 신축 의무 등급 시나리오 (`1_시나리오_신축`)
- `RETROFIT`: 연도별 개수 비율 시나리오 (`1_시나리오_개수`)
- 시나리오 CSV에 없는 유형은 `--baseline` 시나리오(기본값 `기본`)의 값을 따름
- 상수 데이터는 `--constant`, `--emission-change` 등 옵션으로 다른 파일을 지정 가능 (`uv run zeb --help`)

결과 (단위 ktCO2):

- `new.csv`: 신축 계산 (`7_계산_신축`)
- `retrofit.csv`: 개수 계산 (`7_계산_개수`)
- `summary.csv`: 액션(`new`, `retrofit`), 시나리오, 부문, scope, 연도별 종합 (`8_종합`).
  신축과 개수는 각각의 `기본` 시나리오 대비 변화량(`ΔC-ΔC_base`)을 따로 계산하며,
  조합은 `Summary.combine(신축 시나리오, 개수 시나리오)`로 합산한다.
- `wide.csv`: 액션(`new`, `retrofit`)과 시나리오를 열로 두는 wide form 데이터.

## 테스트

```sh
mise run test  # 또는 uv run pytest python/tests
```

`data/ground_truth`의 Excel 계산 기준과 신축, 개수, 종합 결과의 모든 열을 비교한다.
Excel 계산 기준은 `reference/Part1.xlsx`(저장소 미포함)에서 추출한다.

```sh
uv run python python/scripts/extract_ground_truth.py
```
