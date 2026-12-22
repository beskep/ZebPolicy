#import "@preview/fletcher:0.6.0" as fletcher: diagram, edge, node
#import "@preview/lilaq:0.6.0" as lq
#import "template.typ"

#show: template.conf

#set document(title: [제로에너지건축물 온실가스감축 성과분석 및 인증제 고도화 방안 연구])

// ── 보고서 안에서만 쓰는 도구 ────────────────────────────────────────────────
// 시나리오와 계산 결과(data/*.csv)를 읽어 표와 본문 수치를 만든다. 수치를 손으로 옮기지 않는다.
//   - 신축 시나리오의 비교 기준은 현행 로드맵(csv의 "현행", 본문의 "기본 시나리오")이다.
//   - 기축 시나리오의 비교 기준은 전환 의무화 없음(csv의 "기본")이다.
//   - 단위: csv는 ktCO2, 본문은 MtCO2. 감축량은 양수로 표기한다.
#let read-csv(path) = {
  let raw = csv(path)
  let hdr = raw.at(0).map(h => h.trim("\u{feff}"))
  raw.slice(1).map(r => hdr.zip(r).to-dict())
}
#let grade-table = read-csv("data/scenario_grade.csv")
#let retrofit-table = read-csv("data/scenario_retrofit.csv")
#let summary = read-csv("data/output_summary.csv")
#let table-years = ("2025", "2030", "2035", "2040", "2045", "2050")
#let report-years = (2030, 2035, 2040, 2045, 2050)
#let all-years = range(2025, 2051)
#let owners = ("공공", "민간")
#let new-scenarios = ("신축1", "신축2", "신축3", "신축4", "신축5")
#let retro-scenarios = ("기존1", "기존2", "기존3", "기존4")

// 본문 시나리오 이름 → csv 시나리오 이름 (신축 기본 = 현행 로드맵)
#let grade-key(s) = if s == "기본" { "현행" } else { s }
#let ref-of = (new: "현행", retrofit: "기본")

// ── 수치 형식 ────────────────────────────────────────────────────────────────
#let fixed(x, digits) = {
  let v = calc.round(x, digits: digits)
  if v == 0 { v = 0.0 }
  let t = str(v)
  if digits > 0 {
    if not t.contains(".") { t += "." }
    t += "0" * (digits - t.split(".").at(1).len())
  }
  t.replace("-", "−")
}
// 감축량(kt, 음수) → 양수 MtCO2 문자열
#let mt(kt, digits: 2) = fixed(-kt / 1000, digits)
// 비율 → %
#let pct(x, digits: 2) = fixed(100 * x, digits) + "%"

// ── 결과 집계(output_summary.csv) ────────────────────────────────────────────
// 조건에 맞는 행의 배출 변화량 합(kt). 인자를 생략하면 그 차원은 모두 합산한다(연도 생략 = 2025–2050 누적).
#let dc(action, s, year: none, sector: none, scope: none) = {
  summary
    .filter(r => (
      r.action == action
        and r.scenario == s
        and (year == none or r.year == str(year))
        and (sector == none or r.sector == sector)
        and (scope == none or r.scope == scope)
    ))
    .map(r => float(r.at("ΔC")))
    .sum(default: 0.0)
}
// 비교 기준 대비 추가 변화량(kt): 신축은 현행 로드맵, 기축은 전환 없음 대비
#let add(action, s, ..args) = dc(action, s, ..args) - dc(action, ref-of.at(action), ..args)
#let add-new(s, ..args) = if s == "기본" { 0.0 } else { add("new", s, ..args) }
#let add-ret(s, ..args) = if s == "기본" { 0.0 } else { add("retrofit", s, ..args) }
// 신축·기축 조합의 추가 변화량(kt)
#let combo(n, r, ..args) = add-new(n, ..args) + add-ret(r, ..args)

// 기준 배출량(kt). C_REF,sector 열은 배출 범위마다 같은 부문 합계가 반복되므로 직접 배출 행만 쓴다.
#let cref(year, sector: none) = {
  summary
    .filter(r => (
      r.action == "new"
        and r.scenario == "현행"
        and r.scope == "Direct"
        and r.year == str(year)
        and (sector == none or r.sector == sector)
    ))
    .map(r => float(r.at("C_REF,sector")))
    .sum(default: 0.0)
}
// 배출 범위별 기준 배출량(kt): 직접 = LNG·LPG, 간접 = 전력·지역난방(PV 상쇄도 간접 배출 기준과 비교)
#let scope-base = {
  let d = (:)
  for r in read-csv("data/output_new.csv").filter(r => (
    r.scenario == "현행" and r.use + r.scale + r.owner in ("상업A5민간", "공동주택C4민간") and r.scope != "PV"
  )) {
    let k = r.scope + "|" + r.year
    d.insert(k, d.at(k, default: 0.0) + 1000 * float(r.C_REF))
  }
  d
}
#let cref-scope(year, scope) = scope-base.at(scope + "|" + str(year))

// 감축률(양수 %): 범위별 감축률은 해당 범위의 기준 배출량 대비. PV 상쇄는 간접 배출과 합해 간접 기준과 비교
#let rate(kt, year) = pct(-kt / cref(year))
#let rate-direct(kt, year) = pct(-kt / cref-scope(year, "Direct"))
#let rate-indirect(kt, year) = pct(-kt / cref-scope(year, "Indirect"))

// 감축 후 배출량(kt)과 정점 연도
#let emission(n, r, year) = cref(year) + combo(n, r, year: year)
#let peak-year(n, r) = all-years.fold(2025, (best, y) => if emission(n, r, y) > emission(n, r, best) {
  y
} else {
  best
})
// 추가 감축이 처음 0.1 Mt를 넘는 연도
#let first-year(f) = {
  let ys = all-years.filter(y => f(y) < -100)
  if ys.len() == 0 { none } else { ys.first() }
}

// ── 시나리오 표 ──────────────────────────────────────────────────────────────
#let grade-of(s, use, scale, owner, year) = {
  let r = grade-table.filter(r => r.scenario == s and r.use == use and r.scale == scale and r.owner == owner)
  if r.len() == 0 { none } else { r.first().at(year) }
}
#let grade-fill(g) = (
  "ZEB1": rgb("#1b5e20"),
  "ZEB2": rgb("#2e7d32"),
  "ZEB3": rgb("#43a047"),
  "ZEB4": rgb("#81c784"),
  "ZEB5": rgb("#c8e6c9"),
  "Sub5": rgb("#eef6ee"),
).at(g, default: none)

// 시나리오 등급표(허가연도 기준). 비주거는 세 용도의 등급이 같으므로 상업 행으로 대표한다.
// 기본 시나리오와 다른 칸은 굵게 표시한다.
#let grade-grid(name) = {
  let s = grade-key(name)
  let rows = ()
  for (sector, use, scales) in (
    ("비주거", "상업", ("A1", "A2", "A3", "A4", "A5")),
    ("주거", "공동주택", ("C1", "C2", "C3", "C4")),
  ) {
    for o in owners {
      for (i, sc) in scales.enumerate() {
        if i == 0 { rows.push(table.cell(rowspan: scales.len(), align: horizon)[#sector\ #o]) }
        rows.push([#sc])
        for y in table-years {
          let g = grade-of(s, use, sc, o, y)
          let label = if g == none or g == "" { [–] } else if g == "Sub5" { [준ZEB5] } else { [#g] }
          let changed = s != "현행" and g != grade-of("현행", use, sc, o, y)
          rows.push(table.cell(fill: grade-fill(g), text(
            fill: if g in ("ZEB1", "ZEB2") { white } else { black },
            weight: if changed { "bold" } else { "regular" },
            label,
          )))
        }
      }
    }
  }
  table(
    columns: (auto, auto) + (1fr,) * table-years.len(),
    align: center,
    inset: (x: 4pt, y: 3pt),
    table.header([구분], [규모], ..table-years.map(y => [#y])),
    ..rows,
  )
}

// 개보수 시작 연도(정책 연도): 개보수 비율이 처음 0보다 큰 연도
#let retrofit-start(s, use, scale, owner) = {
  let r = retrofit-table.filter(r => r.scenario == s and r.use == use and r.scale == scale and r.owner == owner)
  if r.len() == 0 { return none }
  let ys = range(2023, 2051).filter(y => float(r.first().at(str(y))) > 0)
  if ys.len() == 0 { none } else { ys.first() }
}

// ── 결과 표 ──────────────────────────────────────────────────────────────────
// 연도별 추가 감축량(MtCO2)과 2025–2050 누적, 2050년 감축률
#let trend-table(f, names) = table(
  columns: (auto,) + (1fr,) * (report-years.len() + 2),
  align: (center,) + (right,) * (report-years.len() + 2),
  table.header(
    table.cell(rowspan: 2, align: center + horizon)[시나리오],
    table.cell(colspan: report-years.len(), align: center)[연도별 추가 감축량 (MtCO#sub[2])],
    table.cell(rowspan: 2, align: center + horizon)[누적\ 2025--2050\ (MtCO#sub[2])],
    table.cell(rowspan: 2, align: center + horizon)[2050년\ 감축률],
    ..report-years.map(y => [#y]),
  ),
  ..names
    .map(s => (
      [#s],
      ..report-years.map(y => [#mt(f(s, year: y))]),
      [#mt(f(s), digits: 1)],
      [#rate(f(s, year: 2050), 2050)],
    ))
    .flatten(),
)
// 2050년 감축량의 부문·배출 범위별 구성과 범위별 감축률
#let breakdown-table(f, names) = table(
  columns: (auto,) + (1fr,) * 9,
  align: (center,) + (right,) * 9,
  table.header(
    table.cell(rowspan: 2, align: center + horizon)[시나리오],
    table.cell(colspan: 2, align: center)[부문 (MtCO#sub[2])],
    table.cell(colspan: 3, align: center)[배출 범위 (MtCO#sub[2])],
    table.cell(rowspan: 2, align: center + horizon)[합계\ (MtCO#sub[2])],
    table.cell(colspan: 3, align: center)[기본 시나리오 대비 감축률],
    [비주거], [주거], [직접], [간접], [PV 상쇄], [직접], [간접\ (PV 포함)], [합계],
  ),
  ..names
    .map(s => {
      let y = 2050
      let d = f(s, year: y, scope: "Direct")
      let i = f(s, year: y, scope: "Indirect")
      let p = f(s, year: y, scope: "PV")
      (
        [#s],
        [#mt(f(s, year: y, sector: "비주거"))],
        [#mt(f(s, year: y, sector: "주거"))],
        [#mt(d)],
        [#mt(i)],
        [#mt(p)],
        [*#mt(f(s, year: y))*],
        [#rate-direct(d, y)],
        [#rate-indirect(i + p, y)],
        [#rate(f(s, year: y), y)],
      )
    })
    .flatten(),
)

// ── 산정 방법의 계산 예시 ─────────────────────────────────────────────────────
// output_new.csv, output_retrofit.csv에서 한 유형(상업 A4 민간)의 2050년 행을 골라 계산 과정을 보인다.
#let new-all = read-csv("data/output_new.csv")
#let ex-type = (use: "상업", scale: "A4", owner: "민간")
#let ex-year = 2050
#let ex-pick(rows) = rows.filter(r => (
  r.use == ex-type.use and r.scale == ex-type.scale and r.owner == ex-type.owner and r.year == str(ex-year)
))
#let ex-new-rows = ex-pick(new-all)
#let ex-ret-rows = ex-pick(read-csv("data/output_retrofit.csv"))
// 시나리오 s, 에너지원 f, 배출 범위 sc 행의 열 값(C_REF는 MtCO2, ΔC는 ktCO2)
#let ex-val(rows, s, f, sc, key) = float(rows.find(r => r.scenario == s and r.source == f and r.scope == sc).at(key))
#let ex-new(s, f, sc, key) = ex-val(ex-new-rows, s, f, sc, key)
#let ex-ret(s, f, sc, key) = ex-val(ex-ret-rows, s, f, sc, key)
// 배출계수(kgCO2/kWh) = C_REF / Q
#let ef(f) = {
  let r = ex-new-rows.find(r => r.source == f and r.scope != "PV")
  1e9 * float(r.C_REF) / float(r.Q)
}
// 부문별 재고 지수와 누적 신축 연수
// 예시 유형의 신축4 의무 등급(허가연도)
#let ex-grade(y) = {
  let g = grade-of("신축4", ex-type.use, ex-type.scale, ex-type.owner, str(y))
  if g == "Sub5" { "준ZEB5" } else { g }
}
#let stock-at(sector, year, key) = float(
  new-all.find(r => r.scenario == "현행" and r.sector == sector and r.source == "LNG" and r.year == str(year)).at(key),
)

// NOTE: Level 1 heading 고정
= ZEB 정책에 따른 국가 온실가스 감축 성과 분석 고도화

== ZEB 정책 시행에 따른 온실가스 감축 예상성과 분석 고도화

=== 선행연구의 산정 방법론

- 2025년 선행연구는 ZEB 로드맵에 따른 건물부문 온실가스 감축 성과를 8단계로 산정했다(@table:prev-steps).
  표준모델 선정에서 시나리오 경제성 분석까지 이어지는 절차이며, 본 연구도 이 틀을 유지한다.
- 표준모델은 기준연도(2018년) 이후 에너지효율등급 인증 취득 건축물의 설계 현황을 분석하여 유형(용도·규모·건축주체)별로 선정했다.
  실제 사용 용도, 형상, 설비 종류를 함께 고려하여 비주거용 110개, 주거용 111개 건축물을 표준모델로 정했다.
- 표준모델마다 4개 지역, 8개 등급(Base--ZEB+)의 평가모델을 만들어 총 6,912개 case의 에너지성능을 평가하고, 용도·건축주체·등급별 단위면적당 에너지 절감량과 탄소 감축량을 도출했다.
- 이렇게 구한 단위면적당 감축량에 연도별 ZEB 물량을 곱하고 시나리오별로 합산하면 건물부문 전체의 감축 성과가 된다.
  본 연구가 다루는 Part 1은 이 중 ⑤--⑦단계, 즉 기준선 설정, 시나리오 설정, 연차별 성과 분석을 고도화하는 데 초점을 둔다.

#figure(
  caption: [선행연구의 ZEB 감축 성과 산정 절차],
  table(
    columns: (auto, 1fr),
    align: (left, left),
    table.header([단계], [내용]),
    [① 표준모델 선정], [2018년 이후 인증 취득 건축물 설계 현황으로 유형 분류, 비주거 110개·주거 111개 표준모델 선정],
    [② 성능 평가기준 설정], [인증 취득 건축물의 부문별 설계 현황으로 Base--ZEB+ 등급별 성능평가 변수 입력값 설정],
    [③ 기준 에너지절감량 분석], [4개 지역 × 8개 등급, 총 6,912개 case 평가, 유형·등급별 단위면적당 절감량 도출],
    [④ 물량 분석], [최근 10년 용도별 허가 물량으로 기준 물량 설정, 인증 취득 비율 분석],
    [⑤ Baseline·성과분석 기준 설정],
    [에너지수급통계·국가 온실가스 인벤토리·국토부 통계로 용도별 원단위 도출, 감축량 산정기준 마련],

    [⑥ 시나리오 설정], [현행 ZEB 로드맵(기본)과 탄소중립 실현을 위한 강화 시나리오 설정],
    [⑦ 연차별 탄소저감 성과 분석], [2050년까지 연차별 에너지·온실가스 저감 성과 분석, 탄소중립 기여도 평가],
    [⑧ 시나리오 경제성 분석], [시나리오별 누적 추가공사비 산출, 감축량 대비 비용효과 검토],
  ),
) <table:prev-steps>

=== 성과 분석 방법의 고도화 방향

- 선행연구는 NDC 기준연도인 2018년 배출량이 2050년까지 유지된다고 보고(BAU), 2018년 건축물 현황으로 추정한 에너지·온실가스 원단위에 ZEB 등급별 절감률을 곱해 감축량을 산정했다.
  이 방법은 단순하지만, 앞으로의 건물 재고 증감과 에너지 수요 변화를 반영하지 못하고 직접·간접 배출을 구분하지 않는다는 한계가 있다.
- 본 연구는 배출 종류(직접·간접)별 감축 성과를 산정하기 위해 에너지경제연구원(KEEI)이 2025년 발표한 에너지원별 장기 수요 전망을 기준선으로 쓴다.
  비주거는 서비스부문, 주거는 가정부문 전망에 대응시킨다.
- KEEI 장기 전망에는 ZEB 확산과 에너지 전환 정책이 일부 반영되어 있다.
  따라서 현행 로드맵의 효과가 포함된 KEEI 전망을 기본 시나리오로 두고, 신축·기축 건물의 ZEB 확산 정책에 따른 *추가* 감축량을 분석·평가한다.
- 평가 대상에 기존 건축물의 ZEB 전환(개보수)을 더하고, 결과를 직접 배출·간접 배출·태양광(PV) 발전 상쇄로 나누어 제시한다(@table:compare).
- 두 연구의 차이를 요약하면 다음과 같다.
  - 기준선: 고정된 2018년 배출량에서, 연도별로 변하는 KEEI 전망 배출량으로 바뀌었다.
  - 비교 대상: "ZEB를 적용하지 않은 경우"와 비교하던 것을, "현행 로드맵을 시행하는 경우"와 비교하도록 바꾸었다.
    따라서 올해 결과는 현행 정책에 *더해* 얻을 수 있는 감축량을 뜻하며, 같은 시나리오라도 작년 결과보다 작게 나타난다.
  - 결과 구분: 배출 종류와 신축·기축을 나누어, 어떤 정책 수단이 어느 부문의 배출을 줄이는지 보이도록 했다.

#figure(
  caption: [2025년과 2026년 성과 분석 방법 비교],
  table(
    columns: (auto, 1fr, 1fr),
    align: (left, left, left),
    table.header([구분], [2025년 연구], [2026년 연구]),
    [평가 대상], [신축 ZEB 의무화], [신축 ZEB 의무화 + 기존 건축물 ZEB 전환],
    [기준 배출량],
    [2018년 온실가스 배출량\ (용도별 원단위 × 연면적, 2050년까지 고정)],
    [KEEI 에너지원별 장기 수요 전망(REF)\ × 에너지원별 배출계수(ECO2 설정값)],

    [신축 물량],
    [용도·규모·건축주체별 10개년 평균 허가 연면적(2050년까지 고정)],
    [같은 10개년 평균 × KEEI 재고 지수\ (2050년 비주거 1.16배, 주거 1.03배)],

    [기준 원단위],
    [2018년 건축 물량 기반 평균 × 5대 용도 비율(비주거 0.7, 주거 0.8)],
    [신축 기준건물 원단위(유형·에너지원별, ECO2 평가 결과)],

    [등급별 감축률], [표준건물 대비 온실가스 감축률(합산)], [기준건물 대비 온실가스 감축률(배출 종류별)],
    [배출 범위], [직접 + 간접 합산], [직접 / 간접 / 신재생(PV) 상쇄 구분],
    [결과 지표],
    [2018년 온실가스 배출량 대비 감축량·감축률],
    [기본 시나리오(현행 로드맵) 대비 감축량·감축률(배출 종류별)],
  ),
) <table:compare>

=== 기준 배출량 설정

==== KEEI 장기 에너지 전망의 활용

- 기준 배출량은 KEEI 『2025 장기 에너지전망』 기준 시나리오(REF)의 부문·에너지원별 수요에 에너지원별 배출계수를 곱해 구한다(@table:keei).
- KEEI 전망은 2024·2030·2040·2050년 수요만 제공한다.
  연도별 수요는 구간별 3차 에르미트 보간(PCHIP, Fritsch & Carlson, 1980)으로 추정했다.
  PCHIP은 구간 안에서 단조성을 유지하고 넘침이 생기지 않는다.
  예를 들어 2030년과 2040년 사이에 수요가 늘어나는 구간이라면, 보간한 연도별 값도 그 사이에서만 늘어나고 두 끝값을 벗어나지 않는다.
- KEEI가 제공하는 석유 수요는 LPG와 등유로 나누어 각 배출계수를 적용했다.
  신재생·기타 에너지원의 배출계수는 0으로 두었다.
- KEEI '전기'는 자가발전을 뺀 구매 전력이다.
  건물 태양광 자가발전은 신재생·기타로 집계되므로, 태양광 효과는 구매 전력 감소로 반영된다.

#figure(
  caption: [부문·에너지원별 에너지 수요 전망 (백만 toe)],
  table(
    columns: (auto, auto) + (1fr,) * 5,
    align: (center + horizon, left) + (right,) * 5,
    table.header([부문], [에너지원], [2000], [2024], [2030], [2040], [2050]),
    table.cell(rowspan: 5)[비주거],
    [LPG], [10.45], [3.14], [2.10], [0.89], [0.42],
    [LNG], [1.85], [3.55], [4.84], [6.00], [6.07],
    [전력], [5.86], [15.69], [17.48], [18.65], [17.74],
    [지역난방], [0.10], [0.55], [0.54], [0.55], [0.53],
    [*합계*], [*18.25*], [*22.92*], [*24.96*], [*26.09*], [*24.75*],
    table.hline(stroke: 0.4pt),
    table.cell(rowspan: 5)[주거],
    [LPG], [4.10], [1.75], [1.31], [0.87], [0.63],
    [LNG], [7.35], [10.02], [10.34], [9.79], [9.21],
    [전력], [3.19], [7.26], [7.74], [8.10], [7.91],
    [지역난방], [1.11], [2.09], [2.42], [2.54], [2.58],
    [*합계*], [*15.76*], [*21.12*], [*21.81*], [*21.30*], [*20.33*],
  ),
) <table:keei>

==== 배출계수와 기준 배출량

- 에너지원별 온실가스 배출계수는 ZEB 인증 결과와의 연관성을 고려하여 ECO2에 적용된 값을 연도와 관계없이 고정해 쓴다.
  등급별 변화율을 구하는 시뮬레이션도 ECO2 결과이므로, 기준 배출량과 변화율이 같은 계수 체계를 따른다.
- 에너지원별 국가 배출계수 전망(연도별 변동)은 고려하지 않았다.
  전력 배출계수 감소는 전환부문의 감축 성과에 해당하기 때문이다.
- 기준 배출량은 비주거가 2025년 #fixed(cref(2025, sector: "비주거") / 1000, 1) MtCO#sub[2]에서 2040년 #fixed(cref(2040, sector: "비주거") / 1000, 1) MtCO#sub[2]까지 늘었다가 2050년 #fixed(cref(2050, sector: "비주거") / 1000, 1) MtCO#sub[2]로 줄고, 주거는 #fixed(cref(2025, sector: "주거") / 1000, 1)--#fixed(cref(2035, sector: "주거") / 1000, 1) MtCO#sub[2]로 거의 일정하다(@fig:keei-emission).
- 두 부문 합계는 2025년 #fixed(cref(2025) / 1000, 1) MtCO#sub[2]에서 #peak-year("기본", "기본")년 #fixed(cref(peak-year("기본", "기본")) / 1000, 1) MtCO#sub[2]로 정점에 이른 뒤, 2050년 #fixed(cref(2050) / 1000, 1) MtCO#sub[2]로 줄어든다.
  2050년 기준 배출량 중 직접 배출은 #fixed(cref-scope(2050, "Direct") / 1000, 1) MtCO#sub[2], 간접 배출은 #fixed(cref-scope(2050, "Indirect") / 1000, 1) MtCO#sub[2]로, 전력·지역난방 사용에 따른 간접 배출이 약 #pct(cref-scope(2050, "Indirect") / cref(2050), digits: 0)를 차지한다.
- 이 기준 배출량은 이후 모든 감축률의 분모가 된다.
  기준 배출량은 기존 건물을 포함한 건물부문 전체 배출량이므로, 신축 건물에만 적용되는 정책의 감축률은 수 % 수준으로 작게 나타난다.

#figure(
  caption: [부문·에너지원별 온실가스 배출 전망(기준 배출량)],
  image("assets/keei_emission.png", width: 100%),
) <fig:keei-emission>

==== 기준선과 현행 로드맵의 관계

- KEEI 서비스부문 전망에는 ZEB 의무화 확대, 그린리모델링 지속, 자가발전 확대가 반영되어 있다(KEEI 2025 장기 에너지 전망, p.~58).
- 즉 장기 전망에는 현행 ZEB 확대 로드맵의 효과가 이미 들어 있다.
  따라서 장기 전망을 기본 시나리오로 두고, 추가적인 ZEB 확대에 따른 감축 성과만 기본 시나리오와의 *차이*로 산정한다.
  이렇게 하면 현행 로드맵의 효과를 두 번 계상하지 않는다.

=== 배출 종류별 감축량 분리 분석

- 선행연구는 유형별 표준건물의 Base 모델(2018년)과 등급별 모델의 온실가스 배출 총량으로 감축량을 산정했다.
  본 연구는 국가 NDC 체계를 고려하여 에너지원에 따라 직접 배출량과 간접 배출량을 나누어 분석했다.
- 직접 배출은 건물 안에서 연료(LNG, LPG 등)를 태워 생기는 배출이고, 간접 배출은 건물이 쓰는 전력·지역난방을 생산할 때 발전소 등에서 생기는 배출이다.
  국가 온실가스 통계는 직접 배출만 건물부문으로, 간접 배출은 전환부문으로 집계하므로 둘을 나누어 보아야 정책 효과가 어느 부문의 감축으로 이어지는지 알 수 있다.
- ZEB 인증 등급이 높아질수록 태양광 설치량이 늘어 간접 배출량은 음수로 평가된다(@fig:scope-grade).
  건물이 쓰는 전력보다 태양광 발전량이 많아지면 그만큼 외부 전력 생산을 대체하기 때문이다.
- 바닥난방에 가스보일러를 쓰는 공동주택과, 비전력 설비 설치 의무가 적용되는 공공 비주거 건축물은 ZEB 고등급에서도 직접 배출량이 일정 수준 유지된다.
- 이렇게 나눈 등급별 배출량과 감축량을 써서 ZEB 인증 확대에 따른 건물부문 배출량을 배출 종류별로 전망했다.

#figure(
  caption: [유형·등급별 직접·간접 탄소 배출량],
  image("assets/scope_by_grade.png", width: 100%),
) <fig:scope-grade>

=== 기존 건축물 ZEB 전환 모델

==== 기존건축물 모델 설정

- 기존 건축물의 ZEB 전환에 따른 감축량을 평가하기 위해 분석모델에 "기존건축물 모델"을 추가했다.
- 준공 후 20--30년 이상 지난 건축물은 ZEB 전환보다 멸실 후 신축될 가능성이 높다.
  비용 측면에서 경제적 의사결정이 가능한 범위로 준공 후 15년이 지난 건축물을 주요 전환 대상으로 보고, 기존건축물 모델의 기준연도를 2008년으로 정했다.
- 2008년 당시의 건축물의 에너지절약설계기준, 효율관리기자재 운용규정 등을 참조하여 부문별(건축·기계·전기·신재생) 평가항목 입력값을 설정했다(@table:existing-model).

#figure(
  caption: [기존건축물 모델의 평가항목별 설정값],
  {
    set text(size: 8.5pt)
    table(
      columns: (auto, auto, auto, 1fr, 1fr, 1fr, 1fr, 2.6fr),
      align: (center + horizon, left + horizon, left + horizon, center, center, center, center, left + horizon),
      table.header([구분], table.cell(colspan: 2)[항목], [중부1], [중부2], [남부], [제주], [비고]),
      table.cell(rowspan: 5)[건축],
      table.cell(rowspan: 4)[열관류율\ (외기 직면)],
      [외벽], [0.47], [0.47], [0.58], [0.76],
      table.cell(rowspan: 4)[건축물의 설비기준 등에 관한 규칙(국토해양부령 제33호, 2008.7.10.) 별표 4],
      [지붕], [0.29], [0.29], [0.35], [0.41],
      [바닥], [0.41], [0.41], [0.47], [0.52],
      [창], [3.4], [3.4], [3.8], [4.4],
      table.cell(colspan: 2)[일사에너지투과율(SHGC)], [0.688], [0.688], [0.688], [0.688],
      [건축물의 에너지절약설계기준 별표 1, 별표 4],
      table.hline(stroke: 0.4pt),
      table.cell(rowspan: 10)[기계],
      table.cell(rowspan: 4)[난방설비\ (효율/COP)],
      [EHP], table.cell(colspan: 4)[2.00], [효율관리기자재 운용규정(지식경제부고시 제2008-99호) 별표 3],
      [GHP],
      table.cell(colspan: 4)[1.40],
      [고효율에너지기자재 보급 촉진에 관한 규정(산업통상자원부고시 제2013-3호) 별표 2],
      [보일러],
      table.cell(colspan: 4)[79--80%],
      [건축물의 에너지절약설계기준(건설교통부 고시 제2008-5호) 별지 제1호서식],
      [지역난방], table.cell(colspan: 4)[100%], [–],
      table.cell(rowspan: 4)[냉방설비\ (효율/COP)],
      [EHP], table.cell(colspan: 4)[2.00], [상동],
      [GHP], table.cell(colspan: 4)[1.2], [상동],
      [흡수식(LNG)],
      table.cell(colspan: 4)[1.2],
      [고효율에너지기자재 보급 촉진에 관한 규정(지식경제부고시 제2008-11호) 별표 2],
      [흡수식(지역난방)], table.cell(colspan: 4)[0.6], [–],
      table.cell(rowspan: 2)[환기설비\ (열회수율)],
      [난방], table.cell(colspan: 4)[70%], table.cell(rowspan: 2)[KS B 6879],
      [냉방], table.cell(colspan: 4)[45%],
      table.hline(stroke: 0.4pt),
      [전기], table.cell(colspan: 2)[조명밀도], table.cell(colspan: 4)[12.5 W/m#super[2]],
      [건축물의 에너지절약설계기준 별지 제1호서식],
      [신재생], table.cell(colspan: 2)[태양광 모듈 면적], table.cell(colspan: 4)[–], [–],
    )
  },
) <table:existing-model>

==== 기존건축물 모델의 감축량 평가

- 표준건물로 선정한 비주거·주거 건축물에 대해 기존건축물 모델을 구축하고 에너지 소요량과 온실가스 배출량을 평가했다(@fig:existing-model).
- 기존건축물을 현행 건축물의 에너지절약설계기준에 따른 ZEB 5등급 수준으로 개선하면 온실가스 배출 저감량은 주거용이 평균 10.0 kgCO#sub[2]/m#super[2], 비주거용이 13.7--16.0 kgCO#sub[2]/m#super[2]이다.
  이는 신축 Base 모델 대비 감축량의 약 10배이다.
  신축 Base 모델은 이미 현행 설계기준을 만족하므로 ZEB 5등급과의 성능 차이가 작지만, 2008년 기준으로 지어진 기존 건축물은 성능 차이가 크기 때문이다.
- ZEB 등급이 높아질수록 Base 모델 대비 감축량과 기존건축물 모델 대비 감축량의 차이는 좁아진다.
- 소요 예산과 실현 가능성을 고려할 때, 감축 시나리오에는 기존 건축물의 ZEB 전환 목표 등급을 따로 정해야 한다.
  본 연구는 전환 목표를 ZEB 5등급으로 두었다(@section:retrofit-scenario).

#figure(
  caption: [용도·등급별 단위면적당 탄소 저감량 (Base 대비, 기존건물 대비)],
  image("assets/existing_model.png", width: 100%),
) <fig:existing-model>

=== 에너지원 전환(전기화)에 따른 감축 성과 분석

- 선행연구는 과거 10개년 인증 취득 건축물의 설비 종류를 고려해 표준건물을 선정하고, 설비 종류 변경(에너지원 전환) 없이 Base와 ZEB 등급별 분석모델을 설정했다.
- 본 연구는 히트펌프 보급 활성화 계획에 따른 건물부문 에너지 전환을 고려하여, 표준건물을 전기화했을 때의 에너지 성능과 온실가스 감축량을 분석했다.
  공급 방식(중앙·개별)은 유지하고, 기존 설비 종류에 따라 용량·배관 길이 등 전력 설비로 전환할 때의 ECO2 입력 기준을 정했다(@table:electrification).
- 3천 m#super[2] 미만 소규모 비주거 건축물을 대상으로 전기화 전환 모델의 Base와 ZEB 등급별 온실가스 배출량을 평가했다.

#figure(
  caption: [전기화 설비 전환 시 ECO2 평가항목 입력기준(안)],
  {
    set text(size: 8.5pt)
    table(
      columns: (auto, auto, auto, auto, 1fr),
      align: (center + horizon, center + horizon, center + horizon, center + horizon, left),
      table.header([기존 설비], [사용 용도], [공급 방식], [변경 설비], [평가기준]),
      table.cell(rowspan: 3)[가정용\ 가스보일러\ (70 kW 이하)],
      [난방], [개별식], [EHP],
      [(용량) 해당 설비 적용 공간 면적 합계에 KS B 6879의 난방부하 167 W/m#super[2] 적용,
        (COP) Base·등급별 모델 설정기준 적용,
        (최대 배관 길이) "(가로 + 세로) × 1.2 + 층고 × 층수"],
      [급탕], [개별식], [전기 보일러], [(용량/효율) 2 kW / 100%, (급탕 분배) 개별식·비제어],
      [급탕], [중앙식], [EHP], [(용량) 급탕 전용 보일러이면 기존 설비와 동일, (COP) Base·등급별 기준 적용],
      table.cell(rowspan: 2)[GHP],
      [난방], [개별식], [EHP], [(용량·배관 길이·공급/분배 시스템) 기존 설비와 동일],
      [냉방], [개별식], [EHP], [(용량) 기존 설비와 동일],
    )
  },
) <table:electrification>

- 기존 설비를 유지하는 모델과 전환 모델의 단위면적당 배출량을 비교하면, Base, ZEB 5등급 수준, ZEB 5등급에서는 전기 설비로 전환한 뒤 총 배출량이 늘었다(@fig:electrification).
- 전력의 배출계수가 LNG 등 직접 배출원의 배출계수보다 크기 때문이다.
  태양광 발전량이 연간 소요량을 대체하는 비율이 낮은 저등급에서는 전기화 후 배출량이 늘고, ZEB 2등급 이상 고등급에서는 줄어드는 쪽으로 바뀐다.
- 즉 전기화의 감축 효과는 건물 성능 수준과 전력 배출계수에 함께 좌우된다.
  난방 연료를 전력으로 바꾸면 직접 배출은 줄지만, 늘어난 전력 사용만큼 간접 배출이 늘기 때문이다.
- 이는 ECO2의 전력 배출계수(0.4691 kgCO#sub[2]/kWh)를 쓴 결과이다.
  최근 공표된 국가 전력 배출계수(0.4173 kgCO#sub[2]/kWh)를 쓰면 Base와 ZEB 저등급에서도 전기화로 배출량이 줄어든다.
  전환부문의 노력에 따른 전력 배출계수 감소를 함께 고려해야 한다.

#figure(
  caption: [전기화 전환 시 배출량 변동 (왼쪽: ECO2 전력 배출계수, 오른쪽: 현행 국가 전력 배출계수)],
  image("assets/electrification.png", width: 100%),
) <fig:electrification>

=== 시나리오별 배출량 산정 방법

==== 산정 절차

- 산정의 결과는 정책 시나리오별·연도별(2025--2050) 건물부문 배출량과, 비교 기준 시나리오 대비 배출 변화량이다.
  변화량은 부문(비주거·주거), 에너지원, 배출 범위(직접·간접·PV 상쇄)별로 나누어 산정한다.
- 산정은 공통, 신축, 기축의 세 갈래로 이루어지며(@fig:flow), 단계별 내용과 입력 자료는 @table:calc-steps 와 같다.
  1--3단계는 모든 시나리오에 공통이고, 4--6단계는 신축 시나리오별로, 7--8단계는 기축 시나리오별로 수행한다.
  9단계에서 두 효과를 합치고 비교 기준 시나리오와의 차이를 구한다.
- 계산은 "시나리오 × 건물 유형 × 에너지원 × 연도"를 한 행으로 하여 수행하고, 결과를 배출 범위·부문·연도별로 합산한다.
  건물 유형은 신축·기축 모두 용도(교육사회·상업·기타·공동주택), 규모 구간, 건축주체(공공·민간)의 조합이다.
- 신축 효과와 기축 전환 효과는 서로 다른 건물군에 적용되므로 따로 계산해 더한다.
  기축 전환 대상은 2026년 9월 기준 준공 후 15년 이상인 건물이므로, 2025년 이후 준공되는 신축 건물과 겹치지 않는다.

#figure(
  caption: [시나리오별 신축·기축 온실가스 배출량 평가 과정],
  image("assets/research_flow.svg", width: 100%),
) <fig:flow>

#figure(
  caption: [시나리오별 배출량 산정 단계],
  table(
    columns: (auto, auto, 1fr),
    align: (center, center, left),
    table.header([구분], [단계], [내용]),
    table.cell(rowspan: 3, align: horizon)[공통],
    [1], [KEEI 수요의 연도 보간(PCHIP), 에너지원 대응, 단위 환산(Mtoe → kWh)],
    [2], [기준 배출량 $C_"REF" = Q "EF"$ 산정(ECO2 배출계수)],
    [3], [재고 지수 $I_"stock"$와 누적 신축 연수 $n_"new"$ 산정],
    table.cell(rowspan: 3, align: horizon)[신축],
    [4], [10개년 평균 신축 연면적과 기준건물 원단위로 수요 비중 $q_"new"$ 산정],
    [5], [허가연도 의무 등급 → 준공 코호트별 변화율 → 평균 변화율 $R^p_"avg"$],
    [6], [에너지원별·PV 배출 변화량 $Delta C^p_"new"$ 산정],
    table.cell(rowspan: 2, align: horizon)[기축],
    [7], [노후 비중·연간 전환율·멸실률로 누적 전환 비중 $r^p_"retrofit,cum"$ 산정],
    [8], [평균 변화율 $R^p_"retrofit,avg"$와 배출 변화량 $Delta C^p_"retrofit"$ 산정],
    [결합], [9], [배출 범위별 합산, 비교 기준 시나리오와의 차이와 감축률 산정],
  ),
) <table:calc-steps>

==== 기준 배출량과 시나리오 배출량

- 식의 기호에서 괄호 안은 연도($t$), 부문($s$), 건물 유형($b$), 에너지원($f$)을, 위첨자 $p$는 정책 시나리오를 나타낸다.
  변화량 $Delta C$와 변화율 $R$은 감소를 음수로 나타내며, 본문과 표에서는 감축량을 양수로 바꾸어 표기한다.
- 기준 배출량은 KEEI 부문·에너지원별 수요 $Q$에 에너지원별 배출계수 $"EF"$를 곱한 값이다.
  $
    C_"REF" (t, s, f) = Q(t, s, f) "EF" (f)
  $
  - 배출계수는 ECO2 값을 연도와 관계없이 고정해 쓴다(kgCO#sub[2]/kWh): LNG #fixed(ef("LNG"), 3), LPG #fixed(ef("LPG"), 3), 전력 #fixed(ef("전력"), 4), 지역난방 #fixed(ef("지역난방"), 3).
  - 직접 배출원은 LNG와 LPG, 간접 배출원은 전력과 지역난방이며, 신재생·기타는 배출이 없는 것으로 본다.
- 시나리오 $p$의 배출량은 기준 배출량에 비교 기준 시나리오 대비 변화량을 더한 값이다.
  $
    C^p (t, s, f) = C_"REF" (t, s, f) + [Delta C^p (t, s, f) - Delta C^"기본" (t, s, f)]
  $
  $Delta C^"기본"$은 KEEI 기준선에 이미 들어 있는 현행 로드맵의 변화량이며, 기축은 전환 의무화가 없는 경우가 기준이므로 0이다.
- 배출 변화량은 신축 ZEB 의무화 효과와 기존 건축물 ZEB 전환 효과의 합이며, 배출 범위별 변화량은 에너지원별 변화량을 더해 구한다.
  $
    Delta C^p = Delta C^p_"new" + Delta C^p_"retrofit", quad
    Delta C^p_"직접" = sum_(f in {"LNG", "LPG"}) Delta C^p (t, s, f), quad
    Delta C^p_"간접" = sum_(f in {"전력", "지역난방"}) Delta C^p (t, s, f)
  $
  태양광 발전에 따른 전력 배출 감소($Delta C^p_"PV"$)는 간접 배출과 따로 계산하여 "PV 상쇄"로 제시한다.

==== 신축 ZEB 의무화 효과

- 신축 효과는 기준 배출량에 "신축 건물이 기준 수요에서 차지하는 비중"과 "평균 변화율"을 곱해 구한다.
  $
    Delta C^p_"new" (t, s, f) = C_"REF" (t, s, f) sum_b [n_"new" (t, s) q_"new" (t, b, f) R^p_"avg" (t, b, f)]
  $
  $n_"new" q_"new"$는 2025년 이후 준공된 신축 건물이 기준건물 성능이라고 할 때 그 수요가 KEEI 부문 수요에서 차지하는 비율이다.
- 신축 연면적은 직전 연도 재고에 비례한다고 보고, 2024년 대비 재고 지수 $I_"stock"$(주거: 주택 수 × 평균 주거면적, 비주거: 서비스부문 에너지 수요)로 조정한다.
  따라서 연도 $t$까지의 누적 신축 연면적은 10개년 평균 신축 연면적 $A_"new" (b)$에 누적 신축 연수 $n_"new"$를 곱한 값이 된다.
  $
    n_"new" (t, s) = sum_(t_c = 2025)^t I_"stock" (t_c - 1, s)
  $
  재고가 늘면 해마다 신축 물량도 늘어나므로, 2050년 누적 신축 연수는 비주거 #fixed(stock-at("비주거", 2050, "n_new(t)"), 1)년, 주거 #fixed(stock-at("주거", 2050, "n_new(t)"), 1)년으로 경과 연수(26년)보다 크다.
- 수요 비중 $q_"new"$는 신축 기준건물 1년분의 에너지 사용량을 KEEI 수요로 나눈 값이다.
  $
    q_"new" (t, b, f) = (A_"new" (b) e_"base" (b, f)) / (Q(t, s, f))
  $
  $e_"base"$는 ECO2 기준건물(Base)의 원단위이며, 전력은 KEEI 구매 전력과 맞추기 위해 소요량에 태양광 발전량(음수)을 더한 순 전력을 쓴다.
- 등급별 변화율 $R_"grade" (b, g, f)$는 등급 $g$ 건물과 기준건물의 원단위 차이를 기준건물 원단위로 나눈 값이다.
- 준공연도 $t_c$ 코호트의 등급은 허가연도 $t_c - 2$의 시나리오 의무 등급을 따른다.
  의무 대상이 아니면 기준건물(변화율 0)로 보고, 준ZEB5는 에너지 소요량 변화 없이 PV 상쇄만 있는 것으로 본다.
- 평균 변화율 $R^p_"avg"$는 연도 $t$까지 준공된 코호트의 변화율을 신축 면적으로 가중평균하고 성능 저하를 반영한 값이다.
  $
    R^p_"avg" (t, b, f) = sum_(t_c = 2025)^t [(I_"stock" (t_c - 1, s)) / (n_"new" (t, s)) (1 + R_"deg")^(t - t_c) R_"grade" (b, g^p (t_c - 2, b), f)]
  $
  - $I_"stock" (t_c - 1, s) \/ n_"new" (t, s)$는 누적 신축 면적 중 $t_c$년 준공분의 비중이고, $R_"deg"$는 연간 성능 저하율(음수)이다.
  - 의무 등급이 높아지기 전에 준공된 코호트도 평균에 들어가므로, 평균 변화율은 최근 의무 등급의 변화율보다 작다.
- PV 상쇄는 같은 식에 $f = "전력"$을 넣고, 태양광 변화율 $R_"PV"$와 태양광 열화율 $R_"deg,PV"$를 써서 구한다.
- $C_"REF" = Q "EF"$이므로 신축 항에서는 KEEI 수요 $Q$가 약분된다.
  - 신축 효과는 신축 물량·원단위·변화율로 상향식 산정한 값과 같고, KEEI 전망은 재고 지수를 통해 신축 물량의 연도별 증감에만 영향을 준다.
  - ECO2는 5대 용도만 평가하고 KEEI 수요는 모든 용도를 포함하지만, 같은 이유로 5대 용도 비중도 약분되어 따로 곱하지 않는다.

==== 기존 건축물 ZEB 전환 효과

- 기축 효과는 기준 배출량에 누적 전환 비중, 원단위 보정계수, 5대 용도 비중, 평균 변화율을 곱해 구한다.
  $
    Delta C^p_"retrofit" (t, s, f) = C_"REF" (t, s, f) sum_b [r^p_"retrofit,cum" (t, b) k_"aged" (b) r_"regulated" (s) R^p_"retrofit,avg" (t, b, f)]
  $
- 누적 전환 비중 $r^p_"retrofit,cum"$는 해마다 전환된 노후 건축물 면적을 멸실을 빼고 누적한 값이다.
  // TODO(확인): 산정 방법 문서(2026-11-26)의 정의는 재고 대비 비중이므로 아래 합을 I_stock(t, s)로 나누어야 한다.
  //   output_retrofit.csv의 r_retrofit,cum은 I_stock(t)로 나누지 않은 값이며, 아래 식은 현재 계산(엑셀)에 맞춘 것이다.
  $
    r^p_"retrofit,cum" (t, b) = sum_(t_x = 2025)^t [r^p_"retrofit/yr" (t_x - 2, b) r_"aged" (b) I_"stock" (t_x - 1, s) (1 - r_"demo")^(t - t_x)]
  $
  - $t_x$는 전환 효과가 나타나는 연도(정책 연도 + 2년)이고, $r^p_"retrofit/yr"$는 정책 연도의 연간 전환율(대상 유형은 시작 연도부터 3%)이다.
  - $r_"aged" (b)$는 부문 재고 연면적 중 유형 $b$의 노후 건축물(준공 후 15년 이상)이 차지하는 비중이다.
    용도별 노후 비중에 용도 비중을 곱하고, 신축 물량 비율로 건축주체·규모 유형에 나누어 구한다(기축 기준 물량 참조).
  - $(1 - r_"demo")^(t - t_x)$는 전환한 건물이 이후 연 $r_"demo"$씩 멸실되는 효과이다.
- 평균 변화율 $R^p_"retrofit,avg"$는 전환 코호트의 변화율을 전환 면적으로 가중평균하고 성능 저하를 반영한 값이다.
  $
    R^p_"retrofit,avg" (t, b, f) = sum_(t_x = 2025)^t [w(t_x, t, b) (1 + R_"deg")^(t - t_x) R_"retrofit" (b, f)]
  $
  - $w(t_x, t, b)$는 남아 있는 누적 전환 면적 중 $t_x$년 전환분의 비중이고, $R_"retrofit" (b, f)$는 기존건축물 모델 대비 ZEB 5등급의 변화율이다.
- $k_"aged"$는 대상 건물 원단위 ÷ 재고 평균 원단위(자료가 없어 1로 가정), $r_"regulated"$는 전체 에너지 중 5대 용도의 비중(비주거 0.7, 주거 0.8)이다.
  ECO2 변화율은 5대 용도만 다루는데, 기축 항은 재고 대비 비중을 쓰므로 신축 항과 달리 이 비중이 약분되지 않아 따로 곱한다.
- 같은 이유로 기축 항에서는 KEEI 수요가 약분되지 않고, 기축 효과는 KEEI 기준 배출량에 비례한다.
  예를 들어 KEEI 전망 배출량이 10% 커지면 기축 감축량도 10% 커진다.

==== 계산 예시

- 산정 과정을 구체적으로 보이기 위해, 대규모 민간 상업용 건축물(#ex-type.use #ex-type.scale #ex-type.owner) 유형의 #ex-year;년 LNG 배출 변화량을 계산 결과에서 그대로 옮겨 보인다.
- 신축4 시나리오에서 이 유형의 의무 등급은 허가연도 2035년 #ex-grade(2035), 2040년 #ex-grade(2040), 2045년 #ex-grade(2045)이며, 그 이전에는 #ex-grade(2030)이다.
  - 기준 배출량 $C_"REF"$(비주거 LNG)는 #fixed(ex-new("신축4", "LNG", "Direct", "C_REF"), 2) MtCO#sub[2], 누적 신축 연수 $n_"new"$는 #fixed(ex-new("신축4", "LNG", "Direct", "n_new(t)"), 2)년이다.
    수요 비중 $q_"new"$는 연평균 신축 연면적 #fixed(ex-new("신축4", "LNG", "Direct", "A_new") / 1e6, 2)백만 m#super[2]와 기준건물 LNG 원단위 #fixed(ex-new("신축4", "LNG", "Direct", "e_base"), 1) kWh/m#super[2]로 구한다.
  - ZEB 3등급의 LNG 변화율은 #fixed(ex-new("신축4", "LNG", "Direct", "R_grade"), 3)이지만, 평균 변화율은 #fixed(ex-new("신축4", "LNG", "Direct", "R_avg"), 3)이다.
    2025--2036년 준공분(허가 2023--2034년)은 기준건물 또는 준ZEB5여서 LNG 변화율이 0이고, 이후 코호트도 성능 저하로 효과가 줄기 때문이다.
  $
    Delta C^"신축4"_"new" = #fixed(ex-new("신축4", "LNG", "Direct", "C_REF") * 1000, 0) "kt" times #fixed(ex-new("신축4", "LNG", "Direct", "n_new(t)"), 2) times (#fixed(ex-new("신축4", "LNG", "Direct", "q_new") * 1e4, 2) times 10^(-4)) times (#fixed(ex-new("신축4", "LNG", "Direct", "R_avg"), 4)) = #fixed(ex-new("신축4", "LNG", "Direct", "ΔC"), 2) "ktCO"_2
  $
- 기존4 시나리오에서 이 유형은 #retrofit-start("기존4", ex-type.use, ex-type.scale, ex-type.owner)년부터 연 3%씩 ZEB 5등급으로 전환된다.
  - 노후 비중 $r_"aged"$는 #fixed(ex-ret("기존4", "LNG", "Direct", "r_aged"), 4), #ex-year;년 누적 전환 비중 $r_"retrofit,cum"$는 #fixed(ex-ret("기존4", "LNG", "Direct", "r_retrofit,cum"), 5)이다.
  - 기존건축물 모델 대비 ZEB 5등급의 LNG 변화율은 #fixed(ex-ret("기존4", "LNG", "Direct", "R_grade"), 3)이고, 성능 저하를 반영한 평균 변화율은 #fixed(ex-ret("기존4", "LNG", "Direct", "R_retrofit,avg"), 3)이다.
  $
    Delta C^"기존4"_"retrofit" = #fixed(ex-ret("기존4", "LNG", "Direct", "C_REF") * 1000, 0) "kt" times #fixed(ex-ret("기존4", "LNG", "Direct", "r_retrofit,cum"), 5) times 1 times #fixed(ex-ret("기존4", "LNG", "Direct", "r_regulated"), 1) times (#fixed(ex-ret("기존4", "LNG", "Direct", "R_retrofit,avg"), 4)) = #fixed(ex-ret("기존4", "LNG", "Direct", "ΔC"), 2) "ktCO"_2
  $
  - 같은 유형에서 기축 전환의 LNG 감축량은 신축4의 약 #fixed(ex-ret("기존4", "LNG", "Direct", "ΔC") / ex-new("신축4", "LNG", "Direct", "ΔC"), 0)배이다.
    전환율은 연 3%에 그치지만, 대상인 노후 건축물이 누적 신축 물량보다 훨씬 많고 기존건축물 모델 대비 변화율도 크기 때문이다.

==== 주요 가정

- 허가에서 준공까지 2년이 걸리는 것으로 보아, 정책 연도의 허가분은 2년 뒤부터 효과가 나타난다.
  기존 건축물 전환에도 같은 시차를 적용했다.
- 2025년 이후 준공 건물은 2050년까지 멸실되지 않으며(경과 연수 최대 25년), 전환한 기존 건축물은 연 1%씩 멸실된다.
- 건물 성능은 연 3%, 태양광은 연 0.5%씩 저하된다.
  준공·전환 직후의 감축 효과가 시간이 지나며 조금씩 줄어드는 것을 반영한 것이다.
- 민간 "ZEB 5등급 수준 설계기준"은 성능상 ZEB 5등급 수준(준ZEB5)으로 취급했다.
- 노후 건축물 비중은 2026년 9월 통계로 고정했다.
  분석 기간 중 새로 15년을 넘는 건물의 유입과, 이미 전환한 건물이 대상에서 빠지는 효과는 반영하지 않았다.

=== 기준 물량 설정

==== 신축 기준 물량

- 2025년 연구와 같이 최근 10개년 용도·건축주체·규모별 신축 허가 연면적의 평균을 기준 물량으로 썼다(@table:new-nonres, @table:new-res).
- 규모 구간은 2025년 연구와 같다.
  비주거는 연면적 기준 A1--A5, 주거(공동주택)는 단지 세대수 기준 C1--C4로 구분한다.
- 신축 물량은 경기·금리·부동산 시장의 영향으로 해마다 변동이 커서 직접 예측하기 어렵다.
  그래서 최근 10개년 평균을 기준으로 삼고, 장기 추세만 KEEI 전망으로 조정했다.
- 연도별 신축 물량은 기준 물량에 KEEI 재고 지수를 곱해 재고 증감을 반영했다.
  재고 지수는 2024년 대비 2050년 비주거 1.16배(서비스부문 에너지 수요 기준), 주거 1.03배(주택 수 × 평균 주거면적 기준)이다.

#figure(
  caption: [비주거 신축 기준 물량 (m#super[2]/년)],
  table(
    columns: (auto,) + (1fr,) * 6,
    align: (center,) + (right,) * 6,
    table.header(
      table.cell(rowspan: 2, align: center + horizon)[규모],
      table.cell(colspan: 3, align: center)[공공],
      table.cell(colspan: 3, align: center)[민간],
      [교육사회], [상업], [기타], [교육사회], [상업], [기타],
    ),
    [A1], [139,559], [75,306], [95,072], [70,776], [219,183], [1,328,439],
    [A2], [139,491], [46,752], [67,550], [133,002], [252,673], [1,915,181],
    [A3], [391,928], [225,211], [113,816], [550,415], [1,242,696], [4,313,627],
    [A4], [774,925], [485,885], [123,384], [861,594], [2,334,656], [2,425,128],
    [A5], [504,858], [600,536], [149,166], [1,209,819], [9,604,935], [12,318,358],
  ),
) <table:new-nonres>

#figure(
  caption: [주거(공동주택) 신축 기준 물량 (m#super[2]/년)],
  table(
    columns: (auto,) + (1fr,) * 4,
    align: (center,) + (right,) * 4,
    table.header([건축주체], [C1], [C2], [C3], [C4]),
    [공공], [551,279], [861,769], [3,354,267], [2,888,073],
    [민간], [3,906,775], [9,257,458], [24,462,412], [27,349,690],
  ),
) <table:new-res>

==== 기축 기준 물량

- 국토교통부 건축물 통계의 용도·경과 연수 구간별 연면적을 기축 기준 물량으로 썼다(@table:existing-stock).
  2026년 9월 기준 전국 건축물은 7,438,642동, 43억 75백만 m#super[2]이다.
- 준공 후 15년 이상 지난 건축물을 ZEB 전환 대상으로 정의했다.
  전체 연면적 중 노후 건축물 비중은 주거 66.7%, 교육사회 67.4%, 상업 61.1%, 기타 63.5%이다.
- 분석 기간 동안 15년 이상 노후 건축물의 비중이 일정하다고 가정하고, 연도별 전체 건축물 연면적에 이 비중을 곱해 노후 건축물 물량을 평가했다.
- 용도별 노후 건축물 중 건축주체·규모 유형별 연면적 비율은 과거 10개년 평균 신축 물량의 비율과 같다고 가정했다.
- 기축 전환 효과는 부문 전체의 기준 배출량에 곱해지므로, 노후 건축물 비중은 용도 비중(부문 재고 중 해당 용도의 비중)으로 가중하여 부문 재고 대비 비중으로 환산했다.
  예를 들어 교육사회 건물의 67.4%가 노후 건물이라도, 교육사회가 비주거 재고에서 차지하는 비중만큼만 비주거 전체의 노후 비중에 반영된다.

#figure(
  caption: [용도·경과 연수별 기축 건물 연면적 (백만 m#super[2])],
  table(
    columns: (auto,) + (1fr,) * 4,
    align: (left,) + (right,) * 4,
    table.header([경과 연수], [주거], [교육사회], [상업], [기타]),
    [10년 미만], [416.7], [61.2], [239.4], [122.7],
    [10--15년 미만], [227.2], [43.6], [125.5], [58.9],
    [15--20년 미만], [229.2], [53.6], [94.9], [53.2],
    [20--25년 미만], [267.9], [59.8], [134.2], [45.5],
    [25--30년 미만], [236.6], [49.4], [92.1], [76.5],
    [30--35년 미만], [292.7], [38.2], [107.8], [116.2],
    [35년 이상], [318.4], [56.6], [160.5], [43.3],
    [기타], [26.7], [19.7], [10.2], [10.8],
    table.hline(stroke: 0.4pt),
    [*15년 이상 비중*], [*66.7%*], [*67.4%*], [*61.1%*], [*63.5%*],
  ),
) <table:existing-stock>

== 2050 건물부문 탄소중립 실현을 위한 ZEB 정책 개선 시나리오 제시 및 성과분석

=== 신축 건물 ZEB 확대 시나리오

- 신축 시나리오는 신축 건축물에 적용하는 ZEB 인증 의무의 대상(용도·규모·건축주체)과 의무 등급을 연도별로 정한 것이다.
  2025년 연구의 기본·강화 1--5 시나리오와 같은 등급 경로를 쓰며, 본 연구에서는 이름을 기본, 신축1--신축5로 바꾸었다(@table:new-scenarios).
- 기본 시나리오는 현행 ZEB 로드맵이다.
  앞서 설명한 대로 현행 로드맵의 효과는 KEEI 기준선에 이미 들어 있으므로, 신축1--신축5의 성과는 모두 기본 시나리오에 *더해지는* 감축량으로 제시한다.
- 시나리오는 단계적으로 쌓이는 구조이다.
  신축1은 공공부문만 강화하고, 신축2와 신축3은 민간 대규모·중규모 건축물로 의무를 넓힌다.
  신축4는 민간 의무를 앞당기고 등급을 높이며, 신축5는 여기에 소규모 민간 건축물을 더한다.
- 시나리오별 의무 등급은 @table:grade-base 부터 @table:grade-5 까지 시나리오 하나에 표 하나씩 제시했다.
  - 등급은 허가연도 기준이며, 허가 후 2년 뒤 준공되는 건물부터 효과가 나타난다.
  - 비주거는 교육사회·상업·기타 세 용도의 의무 등급이 같으므로 한 표로 나타냈다.
  - "준ZEB5"는 민간 건축물에 적용되는 "건축물의 에너지절약설계기준"상 ZEB 5등급 수준 성능기준(인증 의무 없음)을, "–"는 의무 대상이 아님을 뜻한다.
  - 기본 시나리오와 등급이 다른 칸은 굵게 표시하여, 각 시나리오에서 무엇이 바뀌었는지 바로 보이도록 했다.

#figure(
  caption: [신축 ZEB 확대 시나리오 개요],
  table(
    columns: (auto, auto, 1fr),
    align: (center, left, left),
    table.header([시나리오], [구성], [주요 내용]),
    [기본],
    [현행 ZEB 로드맵],
    [연면적 1천 m#super[2] 이상 공공건축물의 ZEB 의무 등급을 2050년까지 1등급으로 단계적 강화.
      민간 건축물은 "건축물의 에너지절약설계기준"에 따른 ZEB 5등급 수준 성능기준 의무 적용],

    [신축1],
    [기본 + 공공부문 확대·강화],
    [소규모 비주거 공공건축물(A2)의 의무 등급 강화(2035년 ZEB3 → 2050년 ZEB1).
      공공 공동주택의 의무 등급을 규모에 따라 단계적으로 강화(C4는 2050년 ZEB1).
      민간은 기본과 같음],

    [신축2],
    [기본 + 민간 대규모 의무화],
    [공공은 기본 시나리오 적용.
      대규모 민간건축물(비주거 연면적 1만 m#super[2] 이상, 공동주택 500세대 이상)에 ZEB 5등급 인증 의무(비주거 2035년, 공동주택 2040년\~)],

    [신축3],
    [신축1 + 민간 중·대규모 단계 의무화],
    [공공은 신축1 적용.
      중·대규모 민간건축물(비주거 연면적 3천 m#super[2] 이상, 공동주택 300세대 이상)에 ZEB 5등급 인증 의무를 단계적으로 시행(A5·C3·C4 2035년, C2 2040년, A4 2045년\~)],

    [신축4],
    [신축1 + 민간 중·대규모 조기 의무화·등급 상향],
    [공공은 신축1 적용.
      중·대규모 민간건축물에 인증 의무를 조기 시행(A5·C3·C4 2030년, A4·C2 2035년\~)하고, 의무 등급을 3등급까지 단계적으로 강화(2040년 ZEB4, 2045년 ZEB3)],

    [신축5],
    [신축4 + 소규모 민간 확대],
    [신축4에 더해 소규모 민간건축물(비주거 연면적 5백--1천 m#super[2], 주거 100세대 미만)에 인증 의무 도입(A3·C1 2040년, A2 2045년\~)],
  ),
) <table:new-scenarios>

#figure(caption: [기본 시나리오(현행 ZEB 로드맵)의 신축 ZEB 의무 등급], grade-grid("기본")) <table:grade-base>
#figure(caption: [신축1 시나리오(기본 + 공공부문 확대·강화)의 신축 ZEB 의무 등급], grade-grid("신축1")) <table:grade-1>
#figure(caption: [신축2 시나리오(기본 + 민간 대규모 의무화)의 신축 ZEB 의무 등급], grade-grid("신축2")) <table:grade-2>
#figure(
  caption: [신축3 시나리오(신축1 + 민간 중·대규모 단계 의무화)의 신축 ZEB 의무 등급],
  grade-grid("신축3"),
) <table:grade-3>
#figure(
  caption: [신축4 시나리오(신축1 + 민간 중·대규모 조기 의무화·등급 상향)의 신축 ZEB 의무 등급],
  grade-grid("신축4"),
) <table:grade-4>
#figure(caption: [신축5 시나리오(신축4 + 소규모 민간 확대)의 신축 ZEB 의무 등급], grade-grid("신축5")) <table:grade-5>

=== 기축 건물 ZEB 전환 시나리오 <section:retrofit-scenario>

- 녹색건축물 조성 지원법 제27조의2 신설에 따라 공공건축물을 대상으로 한 그린리모델링 의무화가 2027년 3월부터 시행될 예정이다.
- 이러한 정책 변화를 고려하여, 노후 건축물(사용승인 15년 이상) 중 전환 대상 유형의 연 3%가 ZEB 5등급으로 개보수되는 기존 건물 전환 시나리오를 수립했다.
  전환율 3%는 EU 에너지효율지침(2012/27/EU)의 공공건물 연 3% 개보수 의무를 참조했다.
- 전체 건물에 하나의 전환율을 정하지 않고, 유형(용도·규모·건축주체)별로 전환 대상 여부와 시작 연도를 정했다(@table:retrofit-scenarios).
  대상이 된 유형은 시작 연도부터 2050년까지 매년 노후 건축물의 3%가 ZEB 5등급으로 전환된다.
  - 기본: ZEB 전환 의무화 없음.
    기축 시나리오의 성과는 이 기본 시나리오 대비 감축량이다.
  - 기존1: 관계 법령에 따라 3천 m#super[2] 이상 교육사회용·상업용 공공건물 ZEB 전환(2027년 시행~)
  - 기존2: 기존1 + 공공 ZEB 전환 대상 확대(3천 m#super[2] → 1천 m#super[2])
  - 기존3: 기존2 + 민간 ZEB 전환 추진(연면적 3천 m#super[2] 이상 교육사회용·상업용)
  - 기존4: 기존3 + 공공·민간 공동주택 ZEB 전환 단계적 의무화
- 신축 시나리오와 같이 전환 시작 연도는 정책 연도이며, 공사 기간을 고려해 2년 뒤부터 효과가 나타난다.
  예를 들어 2027년에 시작하는 기존1의 효과는 2029년부터 반영된다.

#figure(
  caption: [기축 건물 ZEB 전환(5등급) 시나리오의 유형별 전환 시작 연도 (연 3%)],
  {
    let cases = ()
    for (sector, uses, scales) in (
      ("비주거", ("교육사회", "상업", "기타"), ("A1", "A2", "A3", "A4", "A5")),
      ("주거", ("공동주택",), ("C1", "C2", "C3", "C4")),
    ) {
      for u in uses {
        for o in owners {
          for sc in scales {
            let starts = retro-scenarios.map(s => retrofit-start(s, u, sc, o))
            if starts.any(v => v != none) { cases.push((sector, u, o, sc, starts)) }
          }
        }
      }
    }
    table(
      columns: (auto, auto, auto, auto) + (1fr,) * retro-scenarios.len(),
      align: center,
      table.header([부문], [용도], [건축주체], [규모], ..retro-scenarios.map(s => [#s])),
      ..cases
        .map(((sector, u, o, sc, starts)) => (
          [#sector],
          [#u],
          [#o],
          [#sc],
          ..starts.map(v => if v == none { [–] } else { table.cell(fill: rgb("#c8e6c9"))[#v] }),
        ))
        .flatten(),
    )
  },
) <table:retrofit-scenarios>

- 표에 없는 유형은 모든 시나리오에서 전환하지 않는다.
  공공 교육사회·상업 A3와 공공 기타 A4·A5는 기존2부터 2035년에, 민간 교육사회·상업 A3는 기존3부터 2045년에 전환을 시작한다.

=== 결과를 읽는 방법

- 이하의 감축량은 모두 비교 기준 시나리오에 *더해지는* 추가 감축량이며, 양수로 표기한다.
  - 신축 시나리오: 기본 시나리오(현행 ZEB 로드맵, KEEI 기준선) 대비
  - 기축 시나리오: ZEB 전환 의무화가 없는 경우 대비
  - 신축·기축 조합: 두 추가 감축량의 합.
    두 정책은 서로 다른 건물군(2025년 이후 준공 신축, 준공 후 15년 이상 기존 건물)에 적용되므로 효과가 겹치지 않는다.
- 감축률은 같은 연도 기준 배출량 대비 비율이다.
  2050년 기준 배출량은 #fixed(cref(2050) / 1000, 1) MtCO#sub[2]이며, 이 중 직접 배출은 #fixed(cref-scope(2050, "Direct") / 1000, 1) MtCO#sub[2], 간접 배출은 #fixed(cref-scope(2050, "Indirect") / 1000, 1) MtCO#sub[2]이다.
  배출 범위별 감축률은 해당 범위의 기준 배출량 대비 비율이며, PV 상쇄는 간접 배출과 합해 간접 배출 기준과 비교한다.
- 배출 범위의 의미는 다음과 같다.
  - 직접: 건물에서 연료(LNG, LPG 등)를 태워 생기는 배출의 감소.
    국가 온실가스 통계의 건물부문 감축에 해당한다.
  - 간접: 전력·지역난방 사용량 절감에 따른 배출 감소
  - PV 상쇄: 건물 태양광 발전이 구매 전력을 대체하여 생기는 배출 감소.
    간접 배출과 PV 상쇄는 국가 통계에서 전환부문 감축으로 집계된다.

=== 신축 ZEB 확산 시나리오 감축 성과

==== 연도별 추가 감축량

- 2050년 추가 감축량은 ZEB 인증 의무가 점차 확대되는 신축1에서 신축5로 갈수록 증가한다(@fig:result-new, @table:result-new-trend).
  신축1은 #mt(add-new("신축1", year: 2050)) MtCO#sub[2], 신축4는 #mt(add-new("신축4", year: 2050)) MtCO#sub[2], 신축5는 #mt(add-new("신축5", year: 2050)) MtCO#sub[2]이다.
- 신축 시나리오의 효과는 늦게 나타나고 2040년 이후 빠르게 커진다.
  - 2030년까지는 모든 신축 시나리오의 추가 감축량이 0이다.
    강화 시나리오의 의무가 빨라도 2030년 허가분부터 적용되고, 허가 후 2년 뒤 준공되기 때문이다.
  - 추가 감축량이 0.1 MtCO#sub[2]를 넘는 연도는 신축4·신축5가 #first-year(y => add-new("신축4", year: y))년, 신축1·신축3이 #first-year(y => add-new("신축3", year: y))년, 신축2가 #first-year(y => add-new("신축2", year: y))년이다.
  - 신축 건물은 해마다 쌓이므로 효과도 누적된다.
    신축4의 추가 감축량은 2040년 #mt(add-new("신축4", year: 2040)) MtCO#sub[2]에서 2050년 #mt(add-new("신축4", year: 2050)) MtCO#sub[2]로 약 #fixed(add-new("신축4", year: 2050) / add-new("신축4", year: 2040), 1)배가 된다.
- 2025--2050년 누적 추가 감축량은 신축4 #mt(add-new("신축4"), digits: 1) MtCO#sub[2], 신축5 #mt(add-new("신축5"), digits: 1) MtCO#sub[2]이다.

#figure(
  caption: [신축 ZEB 확산 시나리오별 배출량 전망 (위: 직접, 가운데: 간접(PV 발전 반영), 아래: 합계)],
  image("assets/result_new.png", width: 88%),
) <fig:result-new>

#figure(
  caption: [신축 시나리오별 기본 시나리오 대비 추가 감축량],
  trend-table(add-new, new-scenarios),
) <table:result-new-trend>

==== 시나리오 간 비교

- 공공부문의 의무를 확대하는 신축1과 중·대규모 민간건축물에 의무를 적용하는 신축4의 2050년 추가 감축량은 약 #fixed(add-new("신축4", year: 2050) / add-new("신축1", year: 2050), 0)배 차이 난다.
  신축 물량 중 공공이 차지하는 비중이 작기 때문에(비주거 9.2%, 주거 10.5%), 공공부문 확산만으로는 감축 효과가 제한적이다.
- 신축1의 추가 감축량 중 #pct(add-new("신축1", year: 2050, sector: "주거") / add-new("신축1", year: 2050), digits: 0)는 주거에서 발생한다.
  공공 공동주택의 의무 등급을 규모별로 높인 효과가 공공 비주거 A2 강화보다 크다.
- 민간 의무화의 범위와 시점에 따라 성과가 크게 달라진다.
  - 신축2(대규모만, 2035·2040년)와 신축3(중·대규모, 2035--2045년 단계 시행)의 2050년 추가 감축량은 각각 #mt(add-new("신축2", year: 2050)) MtCO#sub[2], #mt(add-new("신축3", year: 2050)) MtCO#sub[2]이다.
  - 신축4는 신축3과 대상은 같지만 의무를 5년 앞당기고 등급을 3등급까지 높여, 2050년 추가 감축량이 신축3보다 #mt(add-new("신축4", year: 2050) - add-new("신축3", year: 2050)) MtCO#sub[2] 많다.
    의무 시행 시점과 의무 등급이 대상 확대만큼 중요하다는 뜻이다.
- 소규모 민간 건축물까지 의무를 적용하는 신축5의 2050년 추가 감축량이 가장 크지만(기본 시나리오 대비 #rate(add-new("신축5", year: 2050), 2050)), 신축4보다 #mt(add-new("신축5", year: 2050) - add-new("신축4", year: 2050)) MtCO#sub[2] 많은 데 그친다.
  소규모 건축물은 물량이 작고 의무 시작(2040·2045년)도 늦어 추가 효과가 작다.

==== 감축량의 구성

- 2050년 추가 감축량을 부문과 배출 범위로 나누면 @table:result-new-breakdown 과 같다.
- 신축의 감축 성과는 대부분 태양광(PV) 발전에서 나온다.
  신축4의 2050년 추가 감축량 중 PV 상쇄가 #pct(add-new("신축4", year: 2050, scope: "PV") / add-new("신축4", year: 2050), digits: 0), 간접 배출 감소가 #pct(add-new("신축4", year: 2050, scope: "Indirect") / add-new("신축4", year: 2050), digits: 0), 직접 배출 감소가 #pct(add-new("신축4", year: 2050, scope: "Direct") / add-new("신축4", year: 2050), digits: 0)이다.
  ZEB 등급이 높을수록 에너지 자립률 기준을 맞추기 위해 태양광 설치량이 늘기 때문이다.
- 직접 배출 감축량은 시나리오별 전체 감축량의 4--8% 수준이다.
  신축 기준건물은 이미 현행 설계기준을 만족하므로 연료 사용량 자체가 크게 줄지 않는다.
  연료 감축은 가스보일러 난방을 쓰는 주거부문에서 주로 발생한다(신축4 직접 배출 감축의 #pct(add-new("신축4", year: 2050, scope: "Direct", sector: "주거") / add-new("신축4", year: 2050, scope: "Direct"), digits: 0)).
- 이 때문에 배출 범위별 감축률도 크게 다르다.
  신축4의 2050년 감축률은 직접 배출 #rate-direct(add-new("신축4", year: 2050, scope: "Direct"), 2050), 간접 배출(PV 포함) #rate-indirect(add-new("신축4", year: 2050, scope: "Indirect") + add-new("신축4", year: 2050, scope: "PV"), 2050)이다.

#figure(
  caption: [신축 시나리오별 2050년 추가 감축량의 구성],
  {
    set text(size: 9pt)
    breakdown-table(add-new, new-scenarios)
  },
) <table:result-new-breakdown>

=== 기축 ZEB 전환 시나리오 감축 성과

==== 연도별 추가 감축량

- 2050년 추가 감축량은 ZEB 전환 대상이 점차 확대되는 기존1에서 기존4로 갈수록 증가한다(@fig:result-retrofit, @table:result-retrofit-trend).
  기존4의 2050년 감축량은 #mt(add-ret("기존4", year: 2050)) MtCO#sub[2]로 신축4의 약 #fixed(add-ret("기존4", year: 2050) / add-new("신축4", year: 2050), 1)배이다.
- 기축 전환은 신축보다 효과가 일찍 나타난다.
  공공 전환(기존1)은 2027년에 시작하여 2030년에 이미 #mt(add-ret("기존1", year: 2030)) MtCO#sub[2]를 감축한다.
  반면 신축 강화 시나리오의 2030년 추가 감축량은 0이다.
- 감축량이 크게 늘어나는 시점은 민간 비주거(기존3, 2035년\~)와 공동주택(기존4, 2035·2040년\~)의 전환이 시작된 뒤이다.
  기존4의 추가 감축량은 2035년 #mt(add-ret("기존4", year: 2035)) MtCO#sub[2], 2040년 #mt(add-ret("기존4", year: 2040)) MtCO#sub[2], 2045년 #mt(add-ret("기존4", year: 2045)) MtCO#sub[2]로 늘어난다.
- 효과가 일찍 시작되므로 누적 감축량은 신축보다 크다.
  2025--2050년 누적 추가 감축량은 기존4가 #mt(add-ret("기존4"), digits: 1) MtCO#sub[2]로, 신축4(#mt(add-new("신축4"), digits: 1) MtCO#sub[2])의 약 #fixed(add-ret("기존4") / add-new("신축4"), 1)배이다.

#figure(
  caption: [기축 ZEB 전환 시나리오별 배출량 전망 (위: 직접, 가운데: 간접(PV 발전 반영), 아래: 합계)],
  image("assets/result_retrofit.png", width: 88%),
) <fig:result-retrofit>

#figure(
  caption: [기축 시나리오별 전환 의무화 없음 대비 추가 감축량],
  trend-table(add-ret, retro-scenarios),
) <table:result-retrofit-trend>

==== 시나리오 간 비교

- 공공 ZEB 전환 의무화(기존1)의 2050년 감축량은 #mt(add-ret("기존1", year: 2050)) MtCO#sub[2]이다.
  1천 m#super[2] 이상 공공건물로 전환 의무를 확대해도(기존2) 추가 감축량은 #mt(add-ret("기존2", year: 2050) - add-ret("기존1", year: 2050)) MtCO#sub[2]에 그친다.
  공공 건물은 전체 재고에서 차지하는 비중이 작아, 공공부문 기축 전환만으로는 감축 효과가 제한적이다.
- 민간 중·대규모 비주거 건물을 전환하면(기존3) 2050년 감축량이 #mt(add-ret("기존3", year: 2050)) MtCO#sub[2]로 기존2의 약 #fixed(add-ret("기존3", year: 2050) / add-ret("기존2", year: 2050), 1)배가 된다.
- 기존 공동주택의 전환을 포함하면(기존4) 감축량이 #mt(add-ret("기존4", year: 2050)) MtCO#sub[2]로 기존3의 약 #fixed(add-ret("기존4", year: 2050) / add-ret("기존3", year: 2050), 1)배가 된다.
  주거부문 감축량(#mt(add-ret("기존4", year: 2050, sector: "주거")) MtCO#sub[2])이 비주거와 비슷한 규모로, 노후 공동주택의 ZEB 전환이 기축 감축의 핵심이다.

==== 감축량의 구성

- 기축 전환은 신축보다 에너지 효율 개선의 기여가 크다(@table:result-retrofit-breakdown).
  기존4의 2050년 감축량 중 직접·간접 배출 감소가 #pct((add-ret("기존4", year: 2050, scope: "Direct") + add-ret("기존4", year: 2050, scope: "Indirect")) / add-ret("기존4", year: 2050), digits: 0), PV 상쇄가 #pct(add-ret("기존4", year: 2050, scope: "PV") / add-ret("기존4", year: 2050), digits: 0)이다.
  기존 건축물은 성능이 낮은 상태에서 ZEB 5등급으로 개선되므로, 태양광보다 단열·설비 개선에 따른 절감 폭이 크다.
- 기존4의 직접 배출 감축량은 #mt(add-ret("기존4", year: 2050, scope: "Direct")) MtCO#sub[2]로 전체의 #pct(add-ret("기존4", year: 2050, scope: "Direct") / add-ret("기존4", year: 2050), digits: 0)를 차지하여, 신축보다 직접 배출 기여가 크다.
  직접 배출 감축의 #pct(add-ret("기존4", year: 2050, scope: "Direct", sector: "주거") / add-ret("기존4", year: 2050, scope: "Direct"), digits: 0)는 주거부문 난방 연료 절감에서 발생한다.

#figure(
  caption: [기축 시나리오별 2050년 추가 감축량의 구성],
  {
    set text(size: 9pt)
    breakdown-table(add-ret, retro-scenarios)
  },
) <table:result-retrofit-breakdown>

=== 신축·기축 ZEB 확대 시나리오 감축 성과

==== 조합별 감축량

- 신축 시나리오와 기축 시나리오는 독립적으로 조합할 수 있으며, 조합의 추가 감축량은 두 효과의 합이다(@table:result-matrix).
- 같은 신축 시나리오에서도 기축 전환 범위에 따라 성과가 크게 달라진다.
  예를 들어 신축4에 기존3을 더하면 2050년 #mt(combo("신축4", "기존3", year: 2050)) MtCO#sub[2], 기존4를 더하면 #mt(combo("신축4", "기존4", year: 2050)) MtCO#sub[2]이다.
- 가장 범위가 넓은 신축5 + 기존4의 2050년 감축량은 #mt(combo("신축5", "기존4", year: 2050)) MtCO#sub[2]로, 신축4 + 기존4보다 #mt(combo("신축5", "기존4", year: 2050) - combo("신축4", "기존4", year: 2050)) MtCO#sub[2] 많은 데 그친다.

#figure(
  caption: [신축·기축 시나리오 조합별 2050년 추가 감축량 (MtCO#sub[2]) 및 감축률],
  {
    let rs = ("기본",) + retro-scenarios
    let ns = ("기본",) + new-scenarios
    table(
      columns: (auto,) + (1fr,) * rs.len(),
      align: (center,) + (right,) * rs.len(),
      table.header(
        table.cell(rowspan: 2, align: center + horizon)[신축 시나리오],
        table.cell(colspan: rs.len(), align: center)[기축 시나리오],
        ..rs.map(r => [#r]),
      ),
      ..ns
        .map(n => (
          [#n],
          ..rs.map(r => {
            let v = combo(n, r, year: 2050)
            if n == "신축4" and r == "기존4" {
              table.cell(fill: rgb("#c8e6c9"))[*#mt(v)*\ *(#rate(v, 2050))*]
            } else {
              [#mt(v)\ (#rate(v, 2050))]
            }
          }),
        ))
        .flatten(),
    )
  },
) <table:result-matrix>

==== 신축4 + 기존4 시나리오

- 2050 탄소중립 목표 달성을 위한 신축·기축 ZEB 확산 시나리오로 "신축4 + 기존4"를 채택했다(@fig:result-combined, @table:result-combined).
  - 신축5 + 기존4와의 차이가 작아, 소규모 민간 건축물까지 의무를 넓히는 부담에 비해 추가 효과가 작다.
  - 신축 ZEB 의무화와 기축 ZEB 전환을 병행해야 감축 효과를 극대화할 수 있다.
- 신축4와 기존4를 함께 시행하면 2050년 추가 감축량이 #mt(combo("신축4", "기존4", year: 2050)) MtCO#sub[2]로, 기본 시나리오 대비 감축률 #rate(combo("신축4", "기존4", year: 2050), 2050)를 달성한다.
  이 중 신축이 #mt(add-new("신축4", year: 2050)) MtCO#sub[2], 기축이 #mt(add-ret("기존4", year: 2050)) MtCO#sub[2]를 차지하며, 비주거(#mt(combo("신축4", "기존4", year: 2050, sector: "비주거")) MtCO#sub[2])와 주거(#mt(combo("신축4", "기존4", year: 2050, sector: "주거")) MtCO#sub[2])의 감축량이 비슷하다.
- 2025--2050년 누적 추가 감축량은 #mt(combo("신축4", "기존4"), digits: 1) MtCO#sub[2]이다.

#figure(
  caption: [신축4, 기존4, 신축4 + 기존4 시나리오의 배출량 전망 (위: 직접, 가운데: 간접(PV 발전 반영), 아래: 합계)],
  image("assets/result_combined.png", width: 88%),
) <fig:result-combined>

#figure(
  caption: [신축4 + 기존4 시나리오의 연도별 배출량과 추가 감축량 (MtCO#sub[2])],
  {
    let ys = (2025,) + report-years
    table(
      columns: (auto,) + (1fr,) * ys.len(),
      align: (left,) + (right,) * ys.len(),
      table.header([구분], ..ys.map(y => [#y])),
      [기준 배출량(기본 시나리오)], ..ys.map(y => [#fixed(cref(y) / 1000, 1)]),
      [신축4 추가 감축량], ..ys.map(y => [#mt(add-new("신축4", year: y))]),
      [기존4 추가 감축량], ..ys.map(y => [#mt(add-ret("기존4", year: y))]),
      [*추가 감축량 합계*], ..ys.map(y => [*#mt(combo("신축4", "기존4", year: y))*]),
      [감축 후 배출량], ..ys.map(y => [#fixed(emission("신축4", "기존4", y) / 1000, 1)]),
      [감축률], ..ys.map(y => [#rate(combo("신축4", "기존4", year: y), y)]),
    )
  },
) <table:result-combined>

==== 배출 범위별 성과

- 신축4 + 기존4의 2050년 감축량을 배출 범위별로 보면 직접 배출 #mt(combo("신축4", "기존4", year: 2050, scope: "Direct")) MtCO#sub[2], 간접 배출 #mt(combo("신축4", "기존4", year: 2050, scope: "Indirect")) MtCO#sub[2], PV 상쇄 #mt(combo("신축4", "기존4", year: 2050, scope: "PV")) MtCO#sub[2]이다.
  간접 배출과 PV 상쇄를 합한 #mt(combo("신축4", "기존4", year: 2050, scope: "Indirect") + combo("신축4", "기존4", year: 2050, scope: "PV")) MtCO#sub[2]가 전체의 #pct((combo("신축4", "기존4", year: 2050, scope: "Indirect") + combo("신축4", "기존4", year: 2050, scope: "PV")) / combo("신축4", "기존4", year: 2050), digits: 0)로, 감축 성과가 전력 관련 배출에 집중된다.
- 직접 배출 감축량의 #pct(add-ret("기존4", year: 2050, scope: "Direct") / combo("신축4", "기존4", year: 2050, scope: "Direct"), digits: 0)는 기축 전환에서 발생한다.
  직접 배출 감축률은 #rate-direct(combo("신축4", "기존4", year: 2050, scope: "Direct"), 2050)로, 간접 배출 감축률(PV 포함, #rate-indirect(combo("신축4", "기존4", year: 2050, scope: "Indirect") + combo("신축4", "기존4", year: 2050, scope: "PV"), 2050))보다 훨씬 낮다.
  국가 통계에서 건물부문 감축으로 집계되는 직접 배출을 줄이려면 난방 설비의 전기화 정책을 조기에 확산해야 한다.

==== 배출 정점과 2035 NDC

- 신축4 + 기존4를 시행하면 건물부문 배출 정점이 #peak-year("기본", "기본")년(#fixed(cref(peak-year("기본", "기본")) / 1000, 1) MtCO#sub[2])에서 #peak-year("신축4", "기존4")년(#fixed(emission("신축4", "기존4", peak-year("신축4", "기존4")) / 1000, 1) MtCO#sub[2])으로 앞당겨진다.
- 그러나 2035년 추가 감축량은 #mt(combo("신축4", "기존4", year: 2035)) MtCO#sub[2]로 기준 배출량의 #rate(combo("신축4", "기존4", year: 2035), 2035)에 그친다.
  감축 효과는 2040년(#mt(combo("신축4", "기존4", year: 2040)) MtCO#sub[2]) 이후에 본격적으로 커진다.
- 신축 의무화는 허가·준공을 거쳐 신축 물량이 쌓여야 효과가 나타나고, 기축 전환도 매년 3%씩 누적되기 때문이다.
  2035 NDC에 대한 기여를 높이려면 ZEB 의무 대상 확대와 기축 전환을 조기에 시행하는 방안을 검토해야 한다.

=== 시사점과 한계

==== 시사점

- 현행 ZEB 로드맵의 효과는 KEEI 장기 전망(기준선)에 이미 포함되어 있으므로, 정책 개선의 성과는 기본 시나리오 대비 추가 감축량으로 평가해야 한다.
- 신축의 추가 감축은 중·대규모 민간 건축물의 의무화에서 대부분 발생하며, 의무 시행 시점과 의무 등급이 성과를 크게 좌우한다(신축3 대비 신축4).
  공공부문 확대(신축1)와 소규모 민간 확대(신축5)의 추가 효과는 작다.
- 기축 전환은 민간 중·대규모 비주거 건물과 노후 공동주택을 포함할 때 효과가 크다.
  신축보다 효과가 일찍 나타나고 직접 배출 감축 기여도 커서, 신축 의무화를 보완하는 역할을 한다.
- 신축·기축 정책을 병행하면(신축4 + 기존4) 2050년 기본 시나리오 대비 #rate(combo("신축4", "기존4", year: 2050), 2050)를 감축한다.
  다만 2035년 감축량은 작으므로, NDC 기여를 높이려면 의무 대상 확대를 앞당겨야 한다.

==== 한계와 향후 과제

- 배출계수는 ECO2 고정값을 써서 전력 부문의 탈탄소화를 반영하지 않았다.
  감축 성과의 대부분이 간접 배출과 PV 상쇄이므로, 전력 배출계수가 낮아지는 2040년 이후에는 실제 감축량이 이보다 작을 수 있다.
- KEEI는 REF에 반영한 ZEB 물량·등급 경로와 그린리모델링 규모를 공개하지 않았다.
  REF가 현행 로드맵의 일부만 반영했다면 추가 감축량이 과소평가될 수 있다.
- 노후 건축물 비중을 분석 기간 동안 고정하여 노후화(새로 15년을 넘는 건물의 유입)를 반영하지 않았고, 전환한 건물을 노후 재고에서 빼지 않았다.
- 노후 건축물의 용도 내 건축주체·규모 구성은 재고 자료가 없어 신축 물량 비율로 대신했다.
- 전환율 3%는 국내 그린리모델링 실적과 재정 여건에 비추어 근거를 보완해야 한다.
  기존 건축물은 지붕 여건상 태양광 설치가 제한될 수 있어, 기축 전환의 PV 상쇄량은 상한에 가깝다.
