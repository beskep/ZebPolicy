// 시나리오별 온실가스 감축량 산정 절차 (간략도, 약 27 cm × 8 cm)
// 원본: 2026-11-26 Part1.typ의 @fig:procedure
#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node

#set page(width: 27cm, height: 8cm, margin: 2mm)
#set text(font: ("Source Han Sans KR", "Noto Sans KR"), size: 10pt)
#set par(justify: false)
#set align(center + horizon)

// 단계 상자: 제목, 내용, 자료
#let w = 42mm // 단계 상자 너비
#let step(title, body, src: none, width: w - 8pt) = block(
  width: width,
  {
    strong(title, delta: 200)
    linebreak()
    text(body, fill: luma(10%))
    if src != none {
      linebreak()
      text(size: 6.5pt, fill: luma(90))[자료: #src]
    }
  },
)
#let c-common = (fill: white, stroke: 0.6pt + luma(60))
#let c-new = (fill: rgb("#e8f4ea"), stroke: 0.6pt + rgb("#3f8f55"))
#let c-retrofit = (fill: rgb("#fdf0e3"), stroke: 0.6pt + rgb("#c07a2c"))
#let c-res = (fill: rgb("#f1ecfa"), stroke: 0.6pt + rgb("#6a4fa3"))
#let lane(body, color) = text(size: 8pt, weight: "bold", fill: color, rotate(-90deg, reflow: true, body))

#diagram(
  spacing: (8mm, 6mm),
  node-corner-radius: 2pt,
  node-inset: 6.5pt,
  edge-stroke: 0.6pt + luma(70),

  // 줄 이름
  node((-1, 2), lane([개보수], rgb("#8a5418")), stroke: none),
  node((-1, 1), lane([공통], luma(40)), stroke: none),
  node((-1, 0), lane([신축], rgb("#2d6a3e")), stroke: none),

  // 개보수 (아래)
  node(
    (0, 2),
    step(
      [누적 개보수 비중],
      [$r_"retrofit,cum"$: 노후 비중\ × 연간 개보수율, 멸실],
      src: [노후 건물 통계, 개보수 시나리오],
    ),
    name: <x1>,
    width: w,
    ..c-retrofit,
  ),
  node(
    (1, 2),
    step([개보수 평균 변화율], [$R_"retrofit,avg"$:\ 기존 → ZEB5, 성능 저하], src: [ECO2]),
    name: <x2>,
    width: w,
    ..c-retrofit,
  ),
  node(
    (2, 2),
    step(
      [개보수 효과],
      [$Delta C_"retrofit" = C_"REF" r_"retrofit,cum"$ \ $times k_"aged" r_"regulated" R_"retrofit,avg"$],
    ),
    name: <x3>,
    width: w,
    fill: c-retrofit.fill,
    stroke: 1.2pt + rgb("#c07a2c"),
  ),

  // 공통 (가운데): 세 열을 덮는 상자. 글자는 가운데 칸에 겹쳐 놓아 열 너비에 영향을 주지 않게 한다.
  node((0, 1), box(width: w - 12mm, height: 1mm), name: <ca>, inset: 0pt, stroke: none),
  node((2, 1), box(width: w - 12mm, height: 1mm), name: <cb>, inset: 0pt, stroke: none),
  node(enclose: (<ca>, <cb>), name: <c>, inset: 6mm, ..c-common, layer: -1),
  node(
    (1, 1),
    box(width: w, height: 13mm, place(center + horizon, step(
      [기준 배출량 · 재고 지수],
      [
        KEEI 수요 연도 보간 → $C_"REF" = Q times "EF"$,
        #h(0.4em) 재고 지수 $I_"stock"$, #h(0.4em) 누적 신축 연수 $n_"new"$
      ],
      src: [KEEI 『2025 장기 에너지전망』 REF, ECO2 배출계수],
      width: 125mm,
    ))),
    stroke: none,
  ),

  // 신축 (위)
  node(
    (0, 0),
    step([신축 물량 · 수요 비중], [$q_"new" = A_"new" e_"base" \/ Q$], src: [건축 통계 10개년 평균,\ ECO2 기준건물]),
    name: <n1>,
    width: w,
    ..c-new,
  ),
  node(
    (1, 0),
    step([등급별 평균 변화율], [$R_"avg"$: 연도별 등급 분포,\ 성능 저하], src: [ECO2, 신축 시나리오]),
    name: <n2>,
    width: w,
    ..c-new,
  ),
  node(
    (2, 0),
    step([신축 효과], [$Delta C_"new" = C_"REF" n_"new" q_"new" R_"avg"$]),
    name: <n3>,
    width: w,
    fill: c-new.fill,
    stroke: 1.2pt + rgb("#3f8f55"),
  ),

  // 결합 · 결과 (오른쪽)
  node(
    (3, 1),
    step([시나리오 배출 변화량], [$Delta C = Delta C_"new" + Delta C_"retrofit"$]),
    name: <r1>,
    width: w,
    ..c-res,
  ),
  node(
    (4, 1),
    step([결과], [기본 시나리오(REF) 대비\ 부문 · 배출 범위별 배출량\ (2025--2050 누적)]),
    name: <r2>,
    width: w,
    ..c-res,
  ),

  // 단계 흐름
  edge(<x1>, <x2>, "-|>"),
  edge(<x2>, <x3>, "-|>"),
  edge(<n1>, <n2>, "-|>"),
  edge(<n2>, <n3>, "-|>"),

  // 공통 → 각 줄 (공통 상자의 해당 열 위치에서 수직으로)
  edge((0, 1), <n1>, "--|>", snap-to: (<c>, auto), label: $Q$, label-side: left),
  edge((2, 1), <n3>, "-|>", snap-to: (<c>, auto), label: $C_"REF", n_"new"$, label-side: left),
  edge((0, 1), <x1>, "--|>", snap-to: (<c>, auto), label: $I_"stock"$, label-side: right),
  edge((2, 1), <x3>, "-|>", snap-to: (<c>, auto), label: $C_"REF"$, label-side: right),

  // 결합
  edge(<n3>, (3, 0), <r1>, "-|>"),
  edge(<x3>, (3, 2), <r1>, "-|>"),
  edge(<r1>, <r2>, "-|>"),
)
