// 시나리오별 온실가스 감축량 산정 절차 (약 27 cm × 13.5 cm)
// 원본: 2026-11-26 Part1.typ의 @fig:procedure
#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node

#set page(width: 27cm, height: 13.5cm, margin: 2mm)
#set par(justify: false)
#set align(center + horizon)
#set text(font: ("Source Han Sans KR", "Noto Sans KR"), size: 10pt)
#show math.equation: set text(font: ("New Computer Modern Math", "Source Han Sans KR", "Noto Sans KR"))

// 단계 상자: 제목, 내용, 자료
#let w = 45mm // 단계 상자 너비
#let step(title, body, src: none, width: w - 13pt) = block(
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
#let c-note = (fill: luma(248), stroke: (paint: luma(120), thickness: 0.6pt, dash: "dashed"))
#let lane(body, color) = text(size: 10pt, weight: "bold", fill: color, rotate(-90deg, reflow: true, body))

// 여러 칸을 덮는 상자: 양끝 칸에 보이지 않는 기준점을 두고 감싼다.
// 글자는 가운데 칸에 겹쳐 놓아(place) 열 너비에 영향을 주지 않게 한다.
#let span-anchor(pos, name) = node(
  pos,
  box(width: w - 12mm, height: 1mm),
  name: name,
  inset: 0pt,
  stroke: none,
)

#diagram(
  spacing: (7mm, 10mm),
  node-corner-radius: 2pt,
  node-inset: 6.5pt,
  edge-stroke: 0.6pt + luma(70),

  // 줄 이름
  node((-0.9, 0), lane([신축], rgb("#2d6a3e")), stroke: none),
  node((-0.9, 1), lane([공통], luma(40)), stroke: none),
  node((-0.9, 2), lane([개보수], rgb("#8a5418")), stroke: none),
  node((-0.9, 3), lane([가정], luma(40)), stroke: none),

  // ── 신축 (위) ──────────────────────────────────────────────────────────────
  node(
    (0, 0),
    step(
      [신축 물량 · 누적 연수],
      [10개년 평균 $A_"new" (b)$\ $n_"new" (t) = sum I_"stock" (t_c - 1)$],
      src: [건축 통계 2015–2024],
    ),
    name: <n1>,
    width: w,
    ..c-new,
  ),
  node(
    (1, 0),
    step(
      [수요 비중],
      [$q_"new" = A_"new" e_"base" \/ Q$\ $e_"base"$: 기준건물 원단위],
      src: [ECO2 기준건물],
    ),
    name: <n2>,
    width: w,
    ..c-new,
  ),
  node(
    (2, 0),
    step(
      [등급별 평균 변화율],
      [
        $R_"avg" = sum_g r_"grade" R_"grade"$\
        $times (1 + R_"deg")^(t - t_c)$\ 연도별 의무 등급 적용
      ],
      src: [ECO2 등급별 결과, 신축 시나리오],
    ),
    name: <n3>,
    width: w,
    ..c-new,
  ),
  node(
    (3, 0),
    step([신축 효과], [$Delta C_"new" = C_"REF" n_"new" times q_"new" R_"avg"$]),
    name: <n4>,
    width: w,
    fill: c-new.fill,
    stroke: 1.2pt + rgb("#3f8f55"),
  ),

  // ── 공통 (가운데) ─────────────────────────────────────────────────────────
  span-anchor((0, 1), <ca>),
  span-anchor((3, 1), <cb>),

  node(
    enclose: (<ca>, <cb>),
    name: <c>,
    box(
      width: 1mm,
      height: 14mm,
      place(
        center + horizon,
        step(
          [기준 배출량 · 재고 지수],
          [
            KEEI 수요 연도 보간(PCHIP), 석유 → LPG·등유 분할 →
            $C_"REF" (t, s, f) = Q times "EF"$,
            #h(0.4em) 재고 지수 $I_"stock" (t)$
          ],
          src: [KEEI 『2025 장기 에너지전망』 REF, ECO2 배출계수, 에너지수급통계],
          width: 185mm,
        ),
      ),
    ),
    ..c-common,
  ),

  // ── 개보수 (아래) ─────────────────────────────────────────────────────────
  node(
    (0, 2),
    step(
      [노후 대상 비중],
      [$r_"aged" (b)$: 용도 내 노후 비중\ × 용도 비중 × 유형 배분],
      src: [2026.9 노후 건축물 통계(30년 이상)],
    ),
    name: <x1>,
    width: w,
    ..c-retrofit,
  ),
  node(
    (1, 2),
    step(
      [누적 개보수 비중],
      [$r_"retrofit,cum"$: 시나리오별\ 연 3% 개보수, 1% 멸실],
      src: [개보수 시나리오],
    ),
    name: <x2>,
    width: w,
    ..c-retrofit,
  ),
  node(
    (2, 2),
    step(
      [개보수 평균 변화율],
      [$R_"retrofit,avg"$:\ 기존 모델 → ZEB5],
      src: [ECO2 기존 건축물 모델],
    ),
    name: <x3>,
    width: w,
    ..c-retrofit,
  ),
  node(
    (3, 2),
    step(
      [개보수 효과],
      [
        $Delta C_"retrofit" = C_"REF" r_"retrofit,cum"$\
        $times k_"aged" r_"regulated" R_"retrofit,avg"$\
        (KEEI 수준에 비례)
      ],
    ),
    name: <x4>,
    width: w,
    fill: c-retrofit.fill,
    stroke: 1.2pt + rgb("#c07a2c"),
  ),

  // ── 결합 · 결과 (오른쪽) ──────────────────────────────────────────────────
  node(
    (4.2, 1),
    step(
      [시나리오 배출 변화량],
      [$Delta C = Delta C_"new" + Delta C_"retrofit"$\ 신축 6 × 개보수 5 조합],
    ),
    name: <r1>,
    width: w,
    ..c-res,
  ),
  node(
    (4.2, 2.5),
    step(
      [결과],
      [
        기본 대비 $Delta C - Delta C^"기본"$,\
        부문·배출 범위별 배출량, 2050년 · 2025--2050 누적
      ],
    ),
    name: <r2>,
    width: w,
    ..c-res,
  ),

  // ── 주요 가정 (맨 아래) ───────────────────────────────────────────────────
  span-anchor((0, 3), <na>),
  span-anchor((3, 3), <nb>),
  node(enclose: (<na>, <nb>), name: <note>, inset: 7mm, ..c-note, layer: -1),
  node(
    (1.5, 3),
    box(width: 1mm, height: 14mm, place(center + horizon, block(width: 185mm, {
      set align(left)
      set text(size: 8.5pt, fill: luma(15%))
      grid(
        columns: (1fr, 1fr, 1fr),
        column-gutter: 5mm,
        row-gutter: 2.5mm,
        [*허가→준공 시차* 2년 (개보수 포함)], [*성능 저하* 건물 연 3%, 태양광 0.5%], [*멸실* 개보수 건물 연 1%],

        [*배출계수* ECO2 계수 적용],
        [*5대 용도 비중* $r_"regulated"$: 비주거 0.7, 주거 0.8],
        [*중복 방지* REF에 기본 포함 → 차이로 평가],
      )
    }))),
    stroke: none,
  ),

  // ── 단계 흐름 ─────────────────────────────────────────────────────────────
  edge(<n1>, <n2>, "-|>"),
  edge(<n2>, <n3>, "-|>"),
  edge(<n3>, <n4>, "-|>"),
  edge(<x1>, <x2>, "-|>"),
  edge(<x2>, <x3>, "-|>"),
  edge(<x3>, <x4>, "-|>"),

  // 공통 → 각 줄 (공통 상자의 해당 열 위치에서 수직으로)
  edge((0, 1), <n1>, "--|>", snap-to: (<c>, auto), label: $I_"stock"$, label-side: left),
  edge((1, 1), <n2>, "--|>", snap-to: (<c>, auto), label: $Q$, label-side: left),
  edge((3, 1), <n4>, "-|>", snap-to: (<c>, auto), label: $C_"REF"$, label-side: left),
  edge((1, 1), <x2>, "--|>", snap-to: (<c>, auto), label: $I_"stock"$, label-side: right),
  edge((3, 1), <x4>, "-|>", snap-to: (<c>, auto), label: $C_"REF"$, label-side: right),

  // 결합 · 결과
  let x = 3.55,
  edge(<n4>, (x, 0), (x, 1), <r1>, "-|>"),
  edge(<x4>, (x, 2), (x, 1), <r1>, "-|>"),
  edge(<r1>, <r2>, "-|>"),
)
