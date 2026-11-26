#import "@preview/booktyps:0.1.1": booktabs
#import "@preview/gentle-clues:1.3.1": *
#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node
#import "template.typ": conf

#show: conf

#set par(first-line-indent: (amount: 1em, all: true))
#show figure: set text(size: 9pt)

#set document(title: "ZEB 의무화 시나리오별 온실가스 감축량 산정 방법")
#title()

#align(right)[2026-11-26]

= 개요

본 문서는 신축 건축물 ZEB 인증 의무화와 기존 건축물 ZEB 개보수 정책의 시나리오별 건물부문 온실가스 배출 변화량 산정 방법을 정리한다.
기존 건물 전전화(all-electric) 전환은 배출계수 문제로 평가 대상에서 제외했다.
2026-11-04 판에서 채택한 방안만 남기고, 비교안과 해석용 변수는 생략했다.

#info(title: [Info: 부호 규칙])[
  변화율($R$로 시작하는 기호)과 배출 변화량($Delta C$)은 증감 방향을 부호로 나타낸다.
  감소는 음수, 증가는 양수이다.
  감축 효과를 양수로 보일 때는 $-Delta C$를 "감축량"으로 표기한다.
]

= 계산 절차 <section:procedure>

== 입력, 출력과 기본 발상 <section:concept>

*출력*은 정책 시나리오별·연도별(2025--2050) 건물부문 배출량과, 기본 시나리오(= KEEI REF) 대비 배출 변화량이다.
변화량은 부문(주거·비주거), 에너지원, 배출 범위(직접·간접·신재생 상쇄)별로 나누어 제시한다.

*입력*은 네 묶음이다.

+ *KEEI 『2025 장기 에너지전망』 REF*: 부문·에너지원별 에너지 수요, 주택 수와 평균 주거면적
+ *건축 통계*: 건물 유형(용도·규모·공공/민간)별 최근 10개년 평균 신축 연면적, 용도별 노후 건축물($n_"age"$년 이상) 연면적 비중
+ *건물 에너지 시뮬레이션(ECO2)*: 유형별 기준건물 원단위, ZEB 등급별 변화율
+ *시나리오와 공통 계수*: 허가연도별 의무 등급, 연간 개보수 비율, 배출계수, 성능 저하율, 허가→준공 시차, 5대 용도 비중

기본 발상은 다음과 같다.

- 기준(REF) 배출량과 시나리오 배출량은 KEEI 전망을 따른다.
  기준 배출량은 KEEI 에너지 수요에 배출계수를 곱한 값이다.
- 배출 변화량은 "정책의 영향을 받는 면적 × 단위면적당 사용량 × 변화율"로 정해진다.
  - 신축: 10개년 평균 신축 물량을 KEEI 재고의 증가 속도에 맞춰 매년 누적하고, 신축 기준건물의 시뮬레이션 원단위를 쓴다.
  - 개보수: 노후 건물 비중 × 연간 개보수 비율로 재고 중 개보수 면적의 비중을 구하고, 재고 평균 원단위(5대 용도분)를 쓴다.
  - 변화율: 유형별 시뮬레이션 결과(기준건물 대비)를 쓴다.
    등급이 높을수록 변화율이 크고, 준공·개보수 후 시간이 지나면 성능 저하로 효과가 줄어든다.
- 신축 변화량은 기준 배출량을 곱해도 KEEI 수요가 약분되어 상향식 계산과 같다(@section:basic).
  KEEI 전망은 신축 물량의 증감 속도(재고 지수)로만 신축 변화량에 영향을 준다.
- 개보수 변화량은 재고 대비 비중에 기준 배출량을 곱하므로 KEEI 전망의 수준에 비례한다.
- 따라서 KEEI 전망의 역할은 네 가지이다.
  (i) 기준 배출량과 시나리오 배출량의 수준, (ii) 신축 물량의 연도별 증감, (iii) 개보수 변화량의 크기, (iv) 결과를 기준 대비 비율로 나타낼 때의 분모.
- REF에는 현행 ZEB 로드맵(기본 시나리오)이 이미 반영되어 있으므로, 정책 효과는 기본 시나리오와의 *차이*로 계산한다.

== 절차

@fig:procedure 는 계산 절차 전체를 한 장으로 나타낸 것이다.
각 상자의 작은 글씨는 해당 단계의 입력 자료이고, 세부 단계는 @table:procedure 와 같다.

#figure(
  {
    // 단계 상자: 제목, 식, 입력 자료
    let step(title, ..body, src: none) = {
      set par(justify: false, first-line-indent: 0em)
      set align(center)
      strong(title)
      for b in body.pos() {
        linebreak()
        b
      }
      if src != none {
        linebreak()
        text(size: 6.5pt, fill: luma(90))[자료: #src]
      }
    }
    let c-common = (fill: white, stroke: 0.6pt + luma(60))
    let c-new = (fill: rgb("#e8f4ea"), stroke: 0.6pt + rgb("#3f8f55"))
    let c-retrofit = (fill: rgb("#fdf0e3"), stroke: 0.6pt + rgb("#c07a2c"))
    let c-res = (fill: rgb("#f1ecfa"), stroke: 0.6pt + rgb("#6a4fa3"))
    let c-chk = (fill: rgb("#fff8d6"), stroke: 0.6pt + rgb("#b39b20"))
    let group(..pts, color) = node(
      enclose: pts.pos(),
      fill: color.lighten(92%),
      stroke: (paint: color, thickness: 0.5pt, dash: "dashed"),
      inset: 6pt,
      corner-radius: 5pt,
      layer: -1,
      snap: false,
    )
    let gtitle(pos, body, color) = node(pos, text(size: 7.5pt, weight: "bold", fill: color, body), stroke: none)

    set text(size: 7.5pt)
    diagram(
      spacing: (7mm, 4.5mm),
      node-corner-radius: 3pt,
      node-inset: 4pt,
      edge-stroke: 0.6pt + luma(70),

      // ① 공통: 기준 배출량과 재고 지수
      gtitle((0, 1), [① 공통: KEEI 전망], luma(40)),
      node(
        (1, 1),
        step([연도 보간 (PCHIP)], [2024--2050 연도별 $Q(t, s, f)$], src: [KEEI `A1.6`, `A1.7`]),
        name: <c1>,
        width: 46mm,
        ..c-common,
      ),
      node(
        (1, 2),
        step([에너지원 대응], [석유 → LPG·등유 분할 ($r_"oil"$)], src: [에너지수급통계]),
        name: <c2>,
        width: 46mm,
        ..c-common,
      ),
      node(
        (1, 3),
        step(
          [기준 배출량 · 재고 지수],
          [$C_"REF" = Q times "EF"$, #h(0.3em) $I_"stock"$, #h(0.3em) $n_"new"$],
          src: [ECO2 배출계수, KEEI 수요·주택],
        ),
        name: <c3>,
        width: 46mm,
        ..c-common,
      ),
      edge(<c1>, <c2>, "-|>"),
      edge(<c2>, <c3>, "-|>"),

      // ② 신축 ZEB 의무화
      gtitle((0, 4), [② 신축 ZEB 의무화], rgb("#2d6a3e")),
      node(
        (0, 5),
        step([신축 연면적], [10개년 평균 $A_"new" (b)$], src: [건축 통계 2015--2024]),
        name: <n1>,
        width: 46mm,
        ..c-new,
      ),
      node(
        (0, 6),
        step([수요 비중], [$q_"new" = A_"new" e_"base" \/ Q$], src: [ECO2 신축 기준건물]),
        name: <n2>,
        width: 46mm,
        ..c-new,
      ),
      node(
        (0, 7),
        step([등급 분포], [$r^p_"grade" (t_c, b, g)$], src: [신축 시나리오]),
        name: <n3>,
        width: 46mm,
        ..c-new,
      ),
      node(
        (0, 8),
        step(
          [평균 변화율 $R^p_"avg" (t, b, f)$],
          [$R_"grade" times r^p_"grade" times (1 + R_"deg")^(t - t_c)$],
          src: [ECO2 등급별 결과],
        ),
        name: <n4>,
        width: 46mm,
        ..c-new,
      ),
      node(
        (0, 9),
        step([$Delta C_"new" = C_"REF" n_"new" q_"new" R_"avg"$], [태양광 상쇄 $Delta C_"PV"$는 별도]),
        name: <n5>,
        width: 46mm,
        fill: c-new.fill,
        stroke: 1.2pt + rgb("#3f8f55"),
      ),
      edge(<n1>, <n2>, "-|>"),
      edge(<n2>, <n3>, "-|>"),
      edge(<n3>, <n4>, "-|>"),
      edge(<n4>, <n5>, "-|>"),

      // ③ 기존 건축물 개보수
      gtitle((2, 4), [③ 기존 건축물 개보수], rgb("#8a5418")),
      node(
        (2, 5),
        step([개보수 대상 비중], [$r_"aged" (b)$ ($n_"age"$년 이상)], src: [2026.9 용도별 노후 건축물 통계]),
        name: <x1>,
        width: 46mm,
        ..c-retrofit,
      ),
      node(
        (2, 6),
        step([누적 개보수 비중], [$r^p_"retrofit,cum"$ (멸실 반영)], src: [개보수 시나리오 R0--R1]),
        name: <x2>,
        width: 46mm,
        ..c-retrofit,
      ),
      node(
        (2, 7),
        step([5대 용도 비중 · 원단위 보정], [$r_"regulated" (s)$, $k_"aged" (b)$], src: [선행 연구]),
        name: <x3>,
        width: 46mm,
        ..c-retrofit,
      ),
      node(
        (2, 8),
        step(
          [개보수 평균 변화율],
          [$R^p_"retrofit,avg"$: Base → ZEB5, 성능 저하],
          src: [ECO2 등급별 결과],
        ),
        name: <x4>,
        width: 46mm,
        ..c-retrofit,
      ),
      node(
        (2, 9),
        step(
          [$Delta C_"retrofit" = C_"REF" times r_"retrofit,cum" times k_"aged" times r_"regulated" times R_"retrofit,avg"$],
        ),
        name: <x5>,
        width: 46mm,
        fill: c-retrofit.fill,
        stroke: 1.2pt + rgb("#c07a2c"),
      ),
      edge(<x1>, <x2>, "-|>"),
      edge(<x2>, <x3>, "-|>"),
      edge(<x3>, <x4>, "-|>"),
      edge(<x4>, <x5>, "-|>"),

      // 공통 → 분기 (가운데 열을 따라 내려감)
      edge(<c3>, (1, 6), <n2>, "--|>", label: $Q$, label-side: right),
      edge(<c3>, (1, 6), <x2>, "--|>", label: $I_"stock"$, label-side: left),
      edge(<c3>, (1, 9), <n5>, "-|>", label: $C_"REF", n_"new"$, label-side: right),
      edge(<c3>, (1, 9), <x5>, "-|>", label: $C_"REF"$, label-side: left),

      // ④ 결합 · 점검 · 결과
      gtitle((0, 11), [④ 결합 · 점검 · 결과], rgb("#4b3580")),
      node(
        (1, 11),
        step([시나리오 배출 변화량], [$Delta C^p = Delta C^p_"new" + Delta C^p_"retrofit"$]),
        name: <r1>,
        width: 46mm,
        ..c-res,
      ),
      node(
        (1, 12),
        step([REF = 기본 시나리오], [$C^p = C_"REF" + (Delta C^p - Delta C^"기본")$]),
        name: <r2>,
        width: 46mm,
        ..c-res,
      ),
      node(
        (2, 12),
        step(
          [점검],
          [연료 감소 상한(@eq:fuel-cap)],
          [신축: 상향식 계산과의 일치],
        ),
        name: <r3>,
        width: 46mm,
        ..c-chk,
      ),
      node(
        (1, 13),
        step([결과 보고], [범위별 직접·간접·신재생, 순 효과], [2025--2050 누적, 기본 대비 변화율]),
        name: <r4>,
        width: 46mm,
        ..c-res,
      ),
      node(
        (2, 13),
        step(
          [민감도 분석],
          [국가 배출계수 전망, 신축 물량 자료],
          [$R_"deg"$, $k_"use"$, $r_"retrofit/yr"$, $r_"aged"$ 경로],
        ),
        name: <r5>,
        width: 46mm,
        ..c-chk,
      ),
      edge(<n5>, <r1>, "-|>"),
      edge(<x5>, <r1>, "-|>"),
      edge(<r1>, <r2>, "-|>"),
      edge(<r1>, <r3>, "-|>"),
      edge(<r2>, <r4>, "-|>"),
      edge(<r4>, <r5>, "-|>"),

      // 영역 표시
      group((0, 1), (1, 3), luma(40)),
      group((0, 4), (0, 9), rgb("#3f8f55")),
      group((2, 4), (2, 9), rgb("#c07a2c")),
      group((0, 11), (2, 13), rgb("#6a4fa3")),
    )
  },
  kind: image,
  caption: [시나리오별 온실가스 감축량 산정 절차],
) <fig:procedure>

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (center, left, left),
    table.header([단계], [내용], [자료]),
    [1], [KEEI 에너지원별 수요, 주택 수·평균 주거면적을 연도별로 보간(PCHIP)], [`A1.6`, `A1.7`],
    [2], [에너지원 대응(석유 → LPG·등유 분할), 단위 환산(Mtoe → kWh)], [@table:map, 에너지수급통계],
    [3], [ECO2 배출계수로 기준 배출량 $C_"REF" (t, s, f)$(@eq:cref) 계산], [ECO2],
    [4], [재고 지수 $I_"stock" (t, s)$(@eq:stock-index), 누적 신축 연수 $n_"new" (t, s)$(@eq:n-new) 계산], [KEEI],
    [5],
    [유형별 10개년 평균 $A_"new" (b)$와 기준건물 원단위로 수요 비중 $q_"new" (t, b, f)$(@eq:q-new) 계산],
    [건축 통계, 시뮬레이션],

    [6], [유형·등급·에너지원별 변화율 $R_"grade" (b, g, f)$, $R_"PV" (b, g)$(@eq:rate) 표 작성], [시뮬레이션],
    [7],
    [시나리오별 등급 분포 $r^p_"grade" (t_c, b, g)$ → 평균 변화율 $R^p_"avg" (t, b, f)$(@eq:avg-rate) 계산],
    [시나리오 표],

    [8],
    [대상 비중 $r_"aged" (b)$, 연간 개보수 비율 $r^p_"retrofit/yr" (t_x, b)$ \
      → 누적 개보수 비중 $r^p_"retrofit,cum" (t, b)$(@eq:retrofit-cum) 계산],
    [노후 건축물 통계, 시나리오 표],

    [9],
    [5대 용도 비중 $r_"regulated" (s)$, 원단위 보정 $k_"aged" (b)$, 개보수 평균 변화율 $R^p_"retrofit,avg" (t, b, f)$(@eq:retrofit-avg) 계산],
    [선행 연구, 시뮬레이션],

    [10],
    [에너지원별 변화량(@eq:saving-new, @eq:pv, @eq:saving-retrofit) → 범위별 합산(@eq:scope) \
      → 기본 시나리오와의 차이(@eq:main-ref)로 시나리오 배출량 계산],
    [—],

    [11], [연료 감소량 상한(@eq:fuel-cap) 점검], [—],
  ),
  caption: [계산 절차],
) <table:procedure>

연구진은 1--9단계의 결과를 입력 시트로 정리해 제공한다.
계산 시트는 long form으로 구성한다.

- 신축 시트: 행은 "시나리오 $p$ × 유형 $b$ × 에너지원 $f$(+ 태양광) × 연도 $t$"이다.
  열은 $C_"REF"$, $n_"new"$, $q_"new"$, $R^p_"avg"$이고, 마지막 열에서 네 값을 곱한다.
- 개보수 시트: 행은 "개보수 시나리오 $p$ × 용도 $b$ × 에너지원 $f$(+ 태양광) × 연도 $t$"이다.
  열은 $C_"REF"$, $r^p_"retrofit,cum"$, $k_"aged"$, $r_"regulated"$, $R^p_"retrofit,avg"$이고, 마지막 열에서 다섯 값을 곱한다.
- 결과 시트: 두 시트를 배출 범위·부문·연도별로 합산한다.

== 결정 사항 <section:decisions>

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, left),
    table.header([항목], [채택 방안], [반영]),
    [연도 보간], [KEEI 절점(2024, 2030, 2040, 2050)을 PCHIP으로 보간], [@section:interp],
    [배출계수],
    [ECO2 고정 배출계수.
      국가 배출계수 전망은 민감도 분석에만 사용],
    [@section:ef],

    [신축 물량], [유형별 최근 10개년 평균 신축 연면적 × KEEI 재고 지수], [@section:new],
    [비주거 재고 지수], [KEEI 서비스부문 에너지 수요(5개 에너지원 합) 비례], [@section:stock],
    [계산 단위],
    [에너지원별로 계산한 뒤 배출 범위(직접·간접·신재생 상쇄)로 합산. \
      재고 연면적의 수준은 쓰지 않음],
    [@section:basic],

    [전력·태양광 변화율], [기준건물 순 전력(소요량 + 발전량)을 공통 분모로 사용], [@section:rate],
    [REF의 정책 반영],
    [REF는 현행 ZEB 로드맵(기본 시나리오)을 포함하는 것으로 봄. \
      강화·개보수 시나리오는 기본 시나리오와의 *차이*로 산정],
    [@section:ref],

    [기존 건축물 개보수],
    [$n_"age"$(기본 30년) 이상 건물 중 연 $r_"retrofit/yr"$(기본 3%)가 ZEB5로 개보수. \
      대상 비중은 2026년 9월 용도별 노후 건축물 통계의 비중만 사용],
    [@section:retrofit],

    [전전화 전환], [배출계수 문제로 평가에서 제외], [—],
    [KEEI 전망의 역할],
    [기준선(REF) 배출량, 신축 물량의 증감 속도(재고 지수), 결과 비율의 분모. \
      신축 변화량은 상향식, 개보수 변화량은 기준 배출량에 비례],
    [@section:concept],

    [확인 중], [공공·민간을 구분한 신축 물량 자료, KEEI 연도별 원자료, REF에 반영된 ZEB·그린리모델링 규모], [—],
  ),
  caption: [결정 사항],
) <table:decisions>

= 산정식

== 기호

- *괄호 안 인자*는 어느 연도·부문·유형·에너지원·등급의 값인지를 나타낸다(@table:args).
  연도와 무관한 양은 $t$를 생략한다.
- *아래첨자*는 양의 역할(new, retrofit, grade 등)을, *위첨자 $p$*는 정책 시나리오를 나타낸다.
- 첫 글자로 양의 종류를 구분한다.
  $r$은 비중·비율(0--1), $R$은 변화율(감소 음수, 증가 양수), $k$는 보정계수, $q$는 KEEI 수요 $Q$ 대비 비율, $n$은 연수, $I$는 기준연도 대비 지수.

#figure(
  table(
    columns: (auto, 1fr),
    align: (center, left),
    table.header([인자], [의미]),
    [$t$], [산정(운영)연도],
    [$t_c$], [준공(사용승인)연도],
    [$t_p = t_c - n_"lag"$],
    [허가·정책 적용연도.
      $n_"lag"$는 허가→준공 시차(2년)],

    [$t_x$], [개보수 완료연도],
    [$s$], [부문: 주거 "res"(가정), 비주거 "nres"(서비스)],
    [$b$],
    [
      건물 유형.
      신축 유형 집합 $cal(B)_"new" (s)$는 용도·규모·공공/민간으로 구분한다(e\.g\. 공동주택-C3-공공). \
      개보수 대상 유형 집합 $cal(B)_"retrofit" (s)$는 용도로 구분한다(e\.g\. 상업, 공동주택).
    ],

    [$f$],
    [
      에너지원.
      직접 배출원 $cal(F)_D = {"LNG", "LPG", "kero"}$(등유),
      간접 배출원 $cal(F)_I = {"el", "ht", "dhc"}$(전력, 열, 지역냉난방)
    ],

    [$g$], [성능 등급: "base"(에너지절약설계기준), ZEB5, ZEB4, ZEB3, ZEB2, ZEB1, ZEB+],
    [$p$ (위첨자)],
    [정책 시나리오.
      신축 의무화 시나리오와 개보수 시나리오의 조합],
  ),
  caption: [인자 정의],
) <table:args>

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (center, left, left),
    table.header([기호], [의미], [정의]),
    [$C_"REF" (t, s, f)$], [기준 배출량(KEEI REF)], [@eq:cref],
    [$C^p (t, s, f)$], [시나리오 배출량], [@eq:main],
    [$Delta C^p_"new"$, $Delta C^p_"PV"$, $Delta C^p_"retrofit"$],
    [배출 변화량(신축 ZEB, 태양광, 기존 건축물 개보수).
      감소는 음수],
    [@section:basic],

    [$Q(t, s, f)$], [KEEI 에너지 수요(kWh)], [@section:cref],
    [$"EF" (f)$], [ECO2 배출계수(kgCO#sub[2]/kWh)], [@section:ef],
    [$I_"stock" (t, s)$], [재고 지수(2024년 = 1)], [@eq:stock-index],
    [$n_"new" (t, s)$], [재고 지수로 가중한 누적 신축 연수(년)], [@eq:n-new],
    [$A_"new" (b)$], [유형별 10개년 평균 신축 연면적(m#super[2]/년)], [@eq:new-base],
    [$e_"base"$, $e_"grade"$], [원단위(kWh/m#super[2]): 기준건물, 등급별], [@section:rate],
    [$q_"new"$], [KEEI 수요 대비 신축 기준건물 1년분 수요(1/년)], [@eq:q-new],

    [$R_"grade"$, $R_"PV"$, $R^p_"avg"$], [등급별 변화율, 태양광 변화율, 평균 변화율], [@section:rate],
    [$r^p_"grade"$], [준공 코호트의 등급 분포], [@section:grade],
    [$R_"deg"$, $R_"deg,PV"$], [연간 성능 저하율, 태양광 열화율], [@eq:avg-rate],
    [$n_"age"$], [개보수 대상 기준 연수(기본 30년)], [@section:retrofit],
    [$r_"aged" (b)$], [부문 재고 중 $n_"age"$년 이상 건물(용도 $b$)의 연면적 비중], [@section:retrofit],
    [$r^p_"retrofit/yr"$, $r^p_"retrofit,cum"$],
    [대상 건물 중 연간 개보수 비율, 재고 중 누적 개보수 비중],
    [@eq:retrofit-cum],

    [$k_"aged" (b)$], [대상 건물 원단위 ÷ 재고 평균 원단위(기본 1)], [@eq:saving-retrofit],
    [$r_"regulated" (s)$], [전체 에너지 중 5대 용도(regulated energy) 비중], [@eq:saving-retrofit],
    [$R^p_"retrofit,avg"$], [개보수 평균 변화율(코호트 가중, 성능 저하 포함)], [@eq:retrofit-avg],
    [$r_"demo" (s)$], [노후 건물 연간 멸실률], [@eq:retrofit-cum],
  ),
  caption: [주요 기호],
) <table:symbols>

== 기본식 <section:basic>

계산은 에너지원 $f$ 단위로 수행하고, 결과를 배출 범위로 합산한다.
시나리오 $p$, 부문 $s$, 에너지원 $f$의 연도 $t$ 배출량은 다음과 같다.

$ C^p (t, s, f) = C_"REF" (t, s, f) + Delta C^p (t, s, f) $ <eq:main>

배출 변화량은 신축 ZEB 의무화 효과와 기존 건축물 개보수 효과의 합이다.
두 효과는 서로 다른 건물군(2025년 이후 준공, $n_"age"$년 이상 기존 건물)에 적용되므로 겹치지 않는다.
2025년 이후 준공 건물은 2050년까지 $n_"age"$년이 되지 않는다.

$ Delta C^p (t, s, f) = Delta C^p_"new" (t, s, f) + Delta C^p_"retrofit" (t, s, f) $ <eq:saving>

$
  Delta C^p_"new" (t, s, f)
  = C_"REF" (t, s, f) sum_(b in cal(B)_"new" (s)) [n_"new" (t, s) q_"new" (t, b, f) R^p_"avg" (t, b, f)]
$ <eq:saving-new>

$
  Delta C^p_"PV" (t, s)
  = C_"REF" (t, s, "el") sum_(b in cal(B)_"new" (s)) [n_"new" (t, s) q_"new" (t, b, "el") R^p_"PV,avg" (t, b)]
$ <eq:pv>

개보수 효과 $Delta C^p_"retrofit"$은 @eq:saving-retrofit 로 계산한다.

배출 범위별 변화량은 에너지원별 변화량의 합이다.
태양광 상쇄 $Delta C^p_"PV"$는 간접 배출과 따로 보고한다.

$
  Delta C^p_D (t, s) = sum_(f in cal(F)_D) Delta C^p (t, s, f), quad
  Delta C^p_I (t, s) = sum_(f in cal(F)_I) Delta C^p (t, s, f)
$ <eq:scope>

#info(title: [Info: 곱셈식의 의미])[
  $n_"new" q_"new"$는 "2025년 이후 준공된 신축 건물(기준건물 성능 가정)의 수요가 KEEI 부문 수요에서 차지하는 비율"이다.
  이는 신축 비중 $r_"new" = A_"new,cum" \/ A_"stock"$과 원단위 보정계수 $k_"new" = e_"base" \/ e_"stock"$의 곱과 같다.
  재고 연면적 $A_"stock"$은 두 항 사이에서 약분되므로 계산에 필요 없다.
  또 $C_"REF" = Q "EF"$이므로 $Q$도 약분되어, 결과는 상향식 계산과 같다(부록).
  곱셈식으로 쓰는 이유는 결과를 KEEI 기준 배출량 대비 비율로 해석하기 위함이다.

  예를 들어 KEEI 수요 전망이 모두 2배가 되어도 $Delta C$는 변하지 않고, 기준선 대비 변화율만 절반이 된다.
  따라서 신축 결과는 "KEEI 전망으로 추정한 감축량"이 아니라 "신축 물량·시뮬레이션 원단위·변화율로 상향식 산정한, KEEI REF 기준선 대비 변화량"으로 기술한다.

  개보수 효과는 다르다.
  재고 대비 비중과 재고 평균 원단위를 쓰므로 $Q$가 약분되지 않고, KEEI 기준 배출량에 비례한다(@section:retrofit).
]

#warning[
  *기준 배출량에 변화율을 바로 곱하면 안 된다.*
  $C_"REF"$는 기존 건물을 포함한 부문 전체 배출량이다.
  변화율은 신축 건물에만 적용되므로 반드시 $n_"new" q_"new"$를 함께 곱해야 한다.
]

== 재고 지수와 누적 신축 연수 <section:stock>

재고 지수는 2024년 대비 부문 재고의 크기이다.
신축 물량을 재고의 증가 속도에 맞춰 조정하는 데에만 쓴다(@section:new).

$ I_"stock" (t, s) = (A_"stock" (t, s)) / (A_"stock" (2024, s)) $ <eq:stock-index>

- 주거: KEEI 주택 수 $N(t, h)$와 평균 주거면적 $a_"unit" (t)$로 계산한다.
  $ I_"stock" (t, "res") = (a_"unit" (t) sum_h N(t, h)) / (a_"unit" (2024) sum_h N(2024, h)) $
  $h$는 KEEI 주택 유형(단독, 아파트, 비아파트 공동주택)이다.
  면적 기준(전용/연면적)은 약분된다.
  2050년 값은 약 1.03이다.
- 비주거: KEEI에 연면적 지표가 없으므로 서비스부문 에너지 수요로 대신한다.
  $ I_"stock" (t, "nres") = (sum_f Q(t, "nres", f)) / (sum_f Q(2024, "nres", f)) $
  합계는 KEEI의 5개 에너지원(석유, 도시가스, 전력, 지역난방, 신재생·기타)에 대한 것이다.
  2050년 값은 약 1.16이다.

#warning[
  KEEI 수요에는 원단위 개선이 반영되어 있어, 비주거 재고 지수는 재고 증가를 과소평가할 수 있다.
  2024년 대비 2050년 서비스 산출액은 약 31%, 에너지 수요는 약 16% 늘어난다.
  신재생·기타를 포함하면 태양광 자가발전과 히트펌프 환경열이 구매 전력·연료를 대체해도 합계가 거의 변하지 않는다.
]

신축 연면적이 직전 연도 재고에 비례하면($A_"new" (t_c, b) = A_"new" (b) I_"stock" (t_c - 1, s)$) 누적 신축 연면적은 다음과 같다.

$
  A_"new,cum" (t, b) = A_"new" (b) n_"new" (t, s), quad
  n_"new" (t, s) = sum_(t_c = 2025)^(t) I_"stock" (t_c - 1, s)
$ <eq:n-new>

- $n_"new" (t, s)$는 재고 지수로 가중한 누적 신축 연수(년)로, 부문에만 의존한다.
- 직전 연도($t_c - 1$) 재고를 쓰므로 첫 코호트(2025년 준공)의 신축량은 10개년 평균 $A_"new" (b)$와 같다($I_"stock" (2024) = 1$).
- 2025년 이후 준공 건물은 2050년까지 멸실되지 않는다고 본다(경과 연수가 최대 25년).

== 수요 비중 $q_"new"$ <section:q>

신축 기준건물 1년분의 에너지 사용량이 KEEI 부문 수요에서 차지하는 비중이다.

$ q_"new" (t, b, f) = (A_"new" (b) e_"base" (b, f)) / (Q(t, s, f)) quad ["1/년"] $ <eq:q-new>

- $e_"base" (b, f)$: 유형 $b$ 기준건물의 에너지원 $f$ 원단위(kWh/m#super[2], @section:rate).
  전력은 소요량과 태양광 발전량(음수)을 더한 순 전력이다.
- $q_"new"$는 에너지원 단위로 정의한다.
  범위별로 먼저 합산한 $Q$를 분모로 쓰면 배출계수가 KEEI 부문의 에너지원 구성으로 가중평균되어 결과가 왜곡된다.
- ECO2는 5대 용도(난방, 냉방, 급탕, 조명, 환기)만 평가하고 KEEI 수요는 모든 용도를 포함한다.
  그러나 $q_"new"$와 $C_"REF"$에 모두 같은 $Q$가 들어가므로 5대 용도 비율은 약분되어, 따로 곱할 필요가 없다.
  개보수 항에서는 약분되지 않으므로 5대 용도 비중 $r_"regulated"$를 곱한다(@eq:saving-retrofit).

#warning[
  KEEI 수요가 0인 에너지원(e\.g\. 지역냉방)은 $q_"new"$가 정의되지 않는다.
  이런 에너지원은 부록의 상향식 식으로 직접 계산한다.
]

= KEEI 전망값의 연도 보간 <section:interp>

KEEI 엑셀 파일은 2000, 2024, 2030, 2040, 2050년 값만 제공한다.
산정은 2025--2050년 매년 수행하므로, 2024년 이후 절점을 *PCHIP*(piecewise cubic Hermite interpolating polynomial)으로 보간한다.
PCHIP은 절점 사이에서 단조성을 유지하고 넘침(overshoot)과 음수가 생기지 않는다.
선형·로그선형·3차 스플라인과의 차이는 약 1% 이내로, 결과에 큰 영향을 주지 않는다.

+ *원자료만 보간한다.*
  에너지원별 수요, 주택 수, 평균 주거면적 등 KEEI가 직접 제시한 값을 보간하고, 재고 지수 등 파생값은 연도마다 다시 계산한다.
+ *2000년 값은 절점으로 쓰지 않는다.*
  2000--2024년은 간격이 너무 길다.
+ *보간 결과를 입력 시트로 제공한다.*
  PCHIP은 엑셀 기본 함수가 아니므로 Python으로 미리 계산한다 \
  (`scipy.interpolate.PchipInterpolator`).

KEEI에 연도별 원자료를 요청하고, 확보하면 보간값을 대체한다.

= 입력 항목의 산정

== 기준 배출량 $C_"REF" (t, s, f)$ <section:cref>

KEEI 에너지원을 ECO2 에너지원에 @table:map 과 같이 대응시킨다.

#figure(
  table(
    columns: (auto, auto, auto, 1fr),
    align: (left, left, center, left),
    table.header([KEEI 항목], [에너지원 $f$], [범위], [비고]),
    [도시가스], [LNG], [직접], [],
    [석유], [LPG, 등유(kero)], [직접], [『에너지수급통계』의 부문별 제품 소비 비중 $r_"oil" (s, f)$로 분할],
    [석탄],
    [—],
    [직접],
    [주거 0.16 Mtoe(2024) → 2030년 소멸.
      제외하거나 국가 계수 적용],

    [전기], [el], [간접], [부문별 전력 수요],
    [지역난방], [ht 또는 dhc], [간접], [ECO2의 '열'·'지역냉난방' 정의에 맞춰 배정],
    [신재생·기타],
    [—],
    [—],
    [배출 0.
      건물 태양광 자가발전, 히트펌프 환경열 등],
  ),
  caption: [KEEI 에너지원과 ECO2 에너지원의 대응],
) <table:map>

$ C_"REF" (t, s, f) = Q(t, s, f) "EF" (f) $ <eq:cref>

- $Q(t, s, f)$는 부문 $s$의 에너지원 $f$ 수요(kWh)이다.
  KEEI 수요(Mtoe)에 11.63 TWh/Mtoe를 곱해 환산한다.
- KEEI '전기'는 자가발전을 뺀 구매 전력이다.
  건물 태양광 자가발전은 '신재생·기타'로 집계된다.
- KEEI 통계는 총발열량 기준이다.
  ECO2 배출계수의 발열량 기준이 다르면 환산한다.
- KEEI `A1.14`의 직접 배출량(국가 인벤토리 방식)은 검증용으로만 쓴다.

#figure(
  table(
    columns: (auto, auto, 1fr, 1fr, 1fr, 1fr),
    align: (left, left, right, right, right, right),
    table.header([부문], [항목], [2024], [2030], [2040], [2050]),
    table.cell(rowspan: 5)[주거\ (가정)\ `A1.6`], [도시가스 (Mtoe)], [10.02], [10.34], [9.79], [9.21],
    [석유 (Mtoe)], [1.75], [1.31], [0.87], [0.63],
    [석탄 (Mtoe)], [0.16], [0.02], [0.00], [0.00],
    [전력 (TWh)], [84.4], [90.0], [94.2], [91.9],
    [지역난방 (TWh)], [24.3], [28.1], [29.5], [30.0],
    table.hline(),
    table.cell(rowspan: 4)[비주거\ (서비스)\ `A1.7`], [도시가스 (Mtoe)], [3.55], [4.84], [6.00], [6.07],
    [석유 (Mtoe)], [3.14], [2.10], [0.89], [0.42],
    [전력 (TWh)], [182.4], [203.3], [216.8], [206.2],
    [지역난방 (TWh)], [6.4], [6.3], [6.4], [6.1],
  ),
  caption: [KEEI REF 에너지원별 수요],
) <table:keei>

== 배출계수 <section:ef>

작년 연구와의 연속성과 인증 제도와의 통일성을 위해 ECO2에 내장된 에너지원별 배출계수를 연도와 관계없이 적용한다.

$ "EF" (f) = "EF"_"ECO2" (f) quad (f in {"el", "ht", "dhc", "LNG", "LPG", "kero"}) $ <eq:ef-a>

변화율을 구하는 시뮬레이션도 ECO2 결과이므로, 기준 배출량과 변화율이 같은 계수 체계를 쓴다.
고정 계수는 전력 부문 탈탄소화를 반영하지 않으므로, 2040년 이후 간접 감축량과 태양광 상쇄량은 크게 나온다.
그 차이는 국가 배출계수 전망을 쓴 민감도 분석으로 함께 제시한다(@section:sens).

== 신축 연면적 $A_"new" (b)$ <section:new>

신축 물량은 경기·금리·부동산 시장의 영향으로 연도별 변동이 커서 직접 예측하기 어렵다.
따라서 유형별 최근 10개년 실적의 평균을 기준값으로 쓴다.

$ A_"new" (b) = 1 / 10 sum_(t' = 2015)^(2024) A_"obs" (t', b) $ <eq:new-base>

- $A_"obs" (t', b)$: 연도 $t'$ 유형 $b$(용도·규모·공공/민간)의 신축 연면적.
  건축구분이 신축인 건만 집계한다.
- 허가 기준 자료에는 착공하지 않거나 취소된 물량이 포함된다.
  가능하면 사용승인(준공) 기준으로 집계하고, 허가 기준이면 준공 대비 비율을 확인한다.
- 주거는 세대수 구간(C1--C4) 분류를 위해 연면적과 함께 세대수를 집계한다.
- 유형별 합계를 국토교통부 건축 허가·준공 통계의 용도별 신축 연면적과 대조해 누락·중복을 점검한다.

연도 $t_c$의 신축 연면적은 기준값을 재고 지수로 조정한 값이다.

$ A_"new" (t_c, b) = A_"new" (b) I_"stock" (t_c - 1, s) quad (t_c = 2025, ..., 2050) $ <eq:new-index>

이는 유형별 연간 신축률(직전 연도 재고 대비)이 일정하다는 가정이다.
KEEI 재고를 비율로만 쓰므로 과거 재고 통계와 KEEI 재고의 면적 기준 차이는 약분된다.
허가→준공 시차 $n_"lag"$는 코호트의 정책 연도($t_p = t_c - n_"lag"$)를 정하는 데만 쓴다.

== 기준건물 원단위와 등급별 변화율 <section:rate>

시뮬레이션(ECO2)으로 유형 $b$의 기준건물($g = "base"$)과 등급별 건물의 에너지원별 원단위를 구한다.
실사용 보정계수 $k_"use"$가 있으면 적용한다.

- 연료와 열($f != "el"$): $e_"base" (b, f) = e (b, "base", f)$
- 전력: 태양광 발전량 $e_"PV"$를 음수로 두고, 소요량 $e_"cons"$와 더한 *순 전력*을 기준값으로 쓴다.
  KEEI '전기'가 구매 전력이므로 같은 기준이 된다.
  $ e_"base" (b, "el") = e_"cons" (b, "base") + e_"PV" (b, "base") $

등급별 변화율은 같은 범위의 기준값과의 차이를 기준건물 원단위로 나눈 값이다.

$
  R_"grade" (b, g, f) = (e (b, g, f) - e (b, "base", f)) / (e_"base" (b, f)), wide
  R_"PV" (b, g) = (e_"PV" (b, g) - e_"PV" (b, "base")) / (e_"base" (b, "el"))
$ <eq:rate>

- 전력의 $R_"grade" (b, g, "el")$은 소요량 $e_"cons"$의 차이로 계산한다.
- 전력과 태양광은 분모가 같으므로 $R_"grade" (b, g, "el") + R_"PV" (b, g)$는 순 전력의 변화율이다.
- 기준건물($g = "base"$)에서는 모든 변화율이 0이다.
  계산 후 이 조건을 점검한다.
- 연료와 열은 $R_"grade" = e (b, g, f) \/ e_"base" (b, f) - 1$과 같다.
- 배출계수가 고정이므로 에너지 기준과 배출 기준의 변화율은 같다.

#info[
  분모를 범위별 기준값으로 두고 $e \/ e_"base" - 1$을 쓰면 안 된다.
  분모가 소요량과 발전량의 합인 전력은 기준건물에서도 변화율이 0이 되지 않아, 순 전력 전체가 감소한 것으로 계산된다.
]

=== 시나리오별 등급 분포 $r^p_"grade" (t_c, b, g)$ <section:grade>

준공연도 $t_c$에 유형 $b$ 신축 면적 중 등급 $g$가 차지하는 비율이다(합계 1).
의무 등급은 허가연도 $t_p = t_c - n_"lag"$의 시나리오 값을 따른다.

- 의무 대상: 의무 등급 $g^*$에 커버리지 $r_"cov" (b)$(유형 안의 의무 대상 면적 비율)를 배정한다.
- 비의무 대상: 자발적 인증 비율 $r_"vol" (b)$를 과거 인증 등급 분포로 배분한다.
- 나머지는 "base"로 둔다.
- 민간 "ZEB 5등급 수준 설계기준"은 성능상 ZEB5로 취급한다.

=== 평균 변화율 $R^p_"avg" (t, b, f)$

먼저 준공연도 $t_c$ 코호트의 변화율을 등급 분포로 가중평균한다.

$ macron(R)^p (t_c, b, f) = sum_g [r^p_"grade" (t_c, b, g) R_"grade" (b, g, f)] $ <eq:cohort-rate>

다음으로 연도 $t$까지 준공된 코호트의 변화율을 신축 면적으로 가중평균하고, 성능 저하를 반영한다.

$
  R^p_"avg" (t, b, f) = sum_(t_c = 2025)^(t) [r_"cohort" (t_c, t) dot (1 + R_"deg")^(t - t_c) macron(R)^p (t_c, b, f)], quad
  r_"cohort" (t_c, t) = (I_"stock" (t_c - 1, s)) / (n_"new" (t, s))
$ <eq:avg-rate>

- 등급 합($sum_g$)은 코호트마다 계산하는 $macron(R)^p$이고, 준공연도 합($sum_(t_c)$)은 그 바깥에서 코호트를 합산한다.
  의무 등급 하나만 배정하면($r^p_"grade" = 1$) $macron(R)^p (t_c, b, f) = R_"grade" (b, g^*, f)$이다.
- $r_"cohort" (t_c, t)$는 연도 $t$까지 누적된 신축 면적 중 $t_c$년 준공분의 비중이다.
- $R_"deg"$는 연간 성능 저하율로, 효과가 줄어드는 것이므로 음수로 넣는다(작년 연구 $-0.05$).
- 태양광($R^p_"PV,avg"$)은 $R_"grade"$ 대신 $R_"PV"$를, $R_"deg"$ 대신 패널 열화율 $R_"deg,PV"$(연 $-0.005$ 내외)를 쓴다.

== 기존 건축물 ZEB 개보수 <section:retrofit>

=== 개념과 대상

경과 연수 $n_"age"$년(기본 30년) 이상인 기존 건축물의 일부가 수선으로 ZEB 등급(기본 ZEB5)이 된다고 가정한다.
대상 건물은 2025년 이전 준공 건물이므로, 2025년 이후 준공되는 신축 건물과 겹치지 않는다.
개보수 대상 유형 $b in cal(B)_"retrofit" (s)$는 용도(e\.g\. 상업, 교육사회, 기타, 공동주택)로 구분한다.
공업 용도의 에너지는 KEEI 산업부문에 속하므로 제외한다.

=== 대상 비중과 누적 개보수 비중

$r_"aged" (b)$는 부문 재고 연면적 중 $n_"age"$년 이상인 용도 $b$ 건물의 비중이다.
2026년 9월 용도별 노후 건축물 통계의 *비중*만 쓴다.
연면적 수준은 다른 통계와의 정합성을 확인할 수 없기 때문이다.

매년 대상 건물의 $r^p_"retrofit/yr" (t_x, b)$가 개보수되면, 연도 $t$의 재고 중 누적 개보수 비중은 다음과 같다.

$
  r^p_"retrofit,cum" (t, b) = sum_(t_x = 2025)^(t) [r^p_"retrofit/yr" (t_x, b) times r_"aged" (b) times (I_"stock" (t_x - 1, s)) / (I_"stock" (t, s)) times (1 - r_"demo" (s))^(t - t_x)]
$ <eq:retrofit-cum>

- $t_x$: 개보수 완료연도
- $r_"aged" (b) I_"stock" (t_x - 1, s)$: 직전 연도 재고(2024년 = 1) 대비 대상 건물 면적
- $I_"stock" (t, s)$로 나누어 연도 $t$의 재고 대비 비중으로 바꾼다.
- $(1 - r_"demo" (s))^(t - t_x)$: 개보수한 노후 건물이 이후 멸실되는 효과

=== 개보수 평균 변화율

개보수 등급 $g^p_"retrofit" (t_x)$의 변화율은 신축과 같은 시뮬레이션 결과($R_"grade" (b, g, f)$, @eq:rate)를 쓴다.
개보수 코호트를 면적으로 가중평균하고 성능 저하를 반영한다.

$
  R^p_"retrofit,avg" (t, b, f) = sum_(t_x = 2025)^(t) [r_"retrofit,cohort" (t_x, t, b) times (1 + R_"deg")^(t - t_x) times R_"grade" (b, g^p_"retrofit" (t_x), f)]
$ <eq:retrofit-avg>

$
  r_"retrofit,cohort" (t_x, t, b) = (r^p_"retrofit/yr" (t_x, b) times I_"stock" (t_x - 1, s) times (1 - r_"demo" (s))^(t - t_x)) / (sum_(t'_x = 2025)^(t) [r^p_"retrofit/yr" (t'_x, b) times I_"stock" (t'_x - 1, s) times (1 - r_"demo" (s))^(t - t'_x)])
$

태양광은 $R_"grade"$ 대신 $R_"PV"$를, $R_"deg"$ 대신 $R_"deg,PV"$를 쓴다.

=== 개보수 효과

$
  Delta C^p_"retrofit" (t, s, f)
  = C_"REF" (t, s, f) sum_(b in cal(B)_"retrofit" (s)) [r^p_"retrofit,cum" (t, b) k_"aged" (b) r_"regulated" (s) R^p_"retrofit,avg" (t, b, f)]
$ <eq:saving-retrofit>

- $k_"aged" (b)$: 대상 건물 원단위 ÷ 재고 평균 원단위.
  기본값 1이다.
- $r_"regulated" (s)$: 전체 에너지 중 5대 용도(regulated energy: 난방, 냉방, 급탕, 조명, 환기)의 비중.
  작년 연구의 비주거 0.7, 주거 0.8을 기본값으로 쓴다.
- 태양광 상쇄는 같은 식을 $f = "el"$과 태양광 평균 변화율로 계산해 @eq:pv 와 더한다.

#warning(title: [Warning: 신축 항과 다른 점])[
  신축 항은 $A_"new" e_"base"$로 절대량을 정하므로 KEEI 수요가 약분된다.
  개보수 항은 재고 평균 원단위에 비중을 곱하므로 $Delta C^p_"retrofit"$가 $C_"REF"$에 비례한다.
  같은 이유로 5대 용도 비율도 약분되지 않으므로 $r_"regulated"$를 곱한다.
]

=== 개보수 시나리오

개보수 시나리오는 연간 개보수 비율과 개보수 등급의 경로로 정의한다.

- R0: 추가 개보수 없음(REF와 같음)
- R1: $n_"age" = 30$년 이상 건물 중 연 3%가 ZEB5로 개보수(기본값)

전체 시나리오 $p$는 신축 의무화 시나리오와 개보수 시나리오의 조합이다.
두 효과는 서로 다른 건물군에 적용되므로 따로 계산해 더한다.

=== 유의 사항

+ *REF와의 중복.*
  KEEI는 서비스부문 전망에 그린리모델링 지원 사업의 지속을 반영했다(@section:ref).
  따라서 $r^p_"retrofit/yr"$는 REF에 더한 *추가* 개보수 비율이며, R0(추가 개보수 없음)는 REF와 같다.
+ *변화율의 기준.*
  $R_"grade"$는 신축 기준건물(Base) 대비 값이다.
  노후 건물은 Base보다 성능이 낮으므로 실제 절감(노후 → ZEB5)보다 작고, 결과는 하한에 가깝다.
  $k_"aged" = 1$(노후 건물 원단위 = 재고 평균)도 같은 방향의 보수적 가정이다.
+ *대상 비중의 고정.*
  $r_"aged"$를 2026년 값으로 고정하면, 1996년 이후 준공 건물이 해마다 대상에 들어오는 노후화가 반영되지 않아 후반부를 과소평가한다.
+ *중복 개보수.*
  @eq:retrofit-cum 은 이미 개보수한 건물을 대상에서 빼지 않는다.
  누적 개보수 비중이 $r_"aged"$에 가까워질수록 오차가 커지므로 두 값을 함께 확인한다.
+ *태양광.*
  기존 건물은 지붕 여건상 태양광 설치가 제한될 수 있어, 포함 여부를 민감도 분석에서 다룬다.
+ *연료 감소량의 상한.*
  줄어드는 연료 배출은 REF의 해당 연료 배출을 넘을 수 없다.
  연료 $f in cal(F)_D$에 대해 매년 다음을 확인한다.
  $
    & sum_(b in cal(B)_"new" (s)) [n_"new" (t, s) q_"new" (t, b, f) R^p_"avg" (t, b, f)] \
    & + sum_(b in cal(B)_"retrofit" (s)) [r^p_"retrofit,cum" (t, b) k_"aged" (b) r_"regulated" (s) R^p_"retrofit,avg" (t, b, f)] >= -1
  $ <eq:fuel-cap>

= 계산 예시 (가상 수치)

*신축.*
2040년 비주거, 상업 유형 하나, LNG를 가정한다.

- $Q(2040, "nres", "LNG") = 6.00 "Mtoe" = 69.8 "TWh"$, $"EF" ("LNG") = 0.202$ kgCO#sub[2]/kWh → $C_"REF" = 14.10$ MtCO#sub[2]
- $A_"new" (b) = 9.6 times 10^6$ m#super[2]/년, $e_"base" (b, "LNG") = 11.6$ kWh/m#super[2] → $q_"new" = 1.60 times 10^(-3)$/년
- $n_"new" (2040, "nres") = 17.6$년(2025--2040년, 비주거 재고 지수 가중)
- $R^p_"avg" (2040, b, "LNG") = -0.05$

$ Delta C^p_"new" (2040, "nres", "LNG") = 14.10 times 17.6 times (1.60 times 10^(-3)) times (-0.05) = -0.020 " MtCO"_2 $

상향식으로 계산해도 $9.6 times 10^6 times 17.6 times 11.6 times 0.202 times (-0.05) \/ 10^9 = -0.020$ MtCO#sub[2]로 같다.

*개보수.*
2040년 비주거, 상업 용도 하나, LNG를 가정한다.

- $C_"REF" (2040, "nres", "LNG") = 14.10$ MtCO#sub[2] (신축 예시와 같음)
- $r_"aged" = 0.25$, $r_"retrofit/yr" = 0.03$(2025년부터), $r_"demo" = 0.01$ → $r_"retrofit,cum" (2040) = 0.105$
- $k_"aged" = 1$, $r_"regulated" = 0.7$
- $R_"retrofit,avg" (2040, b, "LNG") = -0.043$ (ZEB5의 LNG 변화율 $-0.060$에 성능 저하 반영)

$ Delta C^p_"retrofit" (2040, "nres", "LNG") = 14.10 times 0.105 times 1 times 0.7 times (-0.043) = -0.044 " MtCO"_2 $

같은 연도 신축 효과(유형 하나)의 약 2배이다.
개보수 항은 $C_"REF"$에 비례하므로, KEEI 수요 전망이 바뀌면 이 값도 같은 비율로 바뀐다.

= 기준 시나리오와의 관계(중복 계상 방지) <section:ref>

KEEI 보고서는 REF의 정책 가정을 다음과 같이 밝히고 있다(PDF 쪽수).

- REF는 현재 시행 중이거나 시행이 확정된 정책 기조가 유지된다는 가정의 기준선이다(p\. ~5, 11).
- 서비스부문 전망에는 *그린리모델링 지원 사업의 지속*, *제로에너지건축물 의무화 제도 확대*, 건물 자가발전 확대, 히트펌프 보급 활성화 정책 기조가 반영되었다(p\. ~68).
- 가정부문은 ZEB 의무화의 반영 여부를 명시하지 않았다.

따라서 REF는 현행 ZEB 로드맵(기본 시나리오)을 포함하는 것으로 본다.
강화 시나리오와 개보수 시나리오는 기본 시나리오와의 *차이*만 변화량으로 계산한다.

$ C^p (t, s, f) = C_"REF" (t, s, f) + [Delta C^p (t, s, f) - Delta C^"기본" (t, s, f)] $ <eq:main-ref>

- $Delta C^"기본"$: 기본 시나리오(신축 의무화 기본, 개보수 R0)의 배출 변화량.
  $Delta C^"R0"_"retrofit" = 0$이다.
- 기본 시나리오의 효과("ZEB 미적용" 대비)는 REF에 이미 포함되어 있으므로 참고값으로만 보고한다.

#warning[
  KEEI는 REF에 반영한 ZEB 물량·등급 경로나 그린리모델링 규모를 공개하지 않았다.
  REF가 기본 시나리오의 일부만 반영했다면 @eq:main-ref 는 강화 시나리오의 효과를 과소평가한다.
  특히 가정부문은 기본 시나리오의 태양광 효과가 KEEI 가정부문 신재생 증가분보다 클 수 있으므로, KEEI에 정책 반영 가정을 확인한다.
]

= 결과 지표

+ 연도별 배출 변화량(MtCO#sub[2], 음수 = 감축): 범위별($D$, $I$, PV)·에너지원별·부문별
+ 2025--2050년 누적 배출 변화량
+ 동일 연도 REF(= 기본 시나리오) 대비 변화율: $sum_f [Delta C^p (t, s, f) - Delta C^"기본" (t, s, f)] \/ sum_f C_"REF" (t, s, f)$
+ 효과 구분: 신축 ZEB 의무화($Delta C^p_"new"$, $Delta C^p_"PV"$)와 기존 건축물 개보수($Delta C^p_"retrofit"$)를 따로 제시한 뒤 합산.
  개보수 효과는 KEEI 기준 배출량에 비례한다는 점을 함께 밝힌다.
+ 정책적 해석: 직접 배출 감축은 건물부문(NDC) 기여분, 간접 배출 감축과 태양광 상쇄는 전환부문 기여분이다.
  고정 배출계수 결과는 인증 제도 기준의 감축 잠재량이다.

= 민감도 분석 <section:sens>

- *전력 배출계수 경로.*
  전력 배출계수를 KEEI REF 발전·열생산 부문 배출원단위의 변화율로 낮춘다.
  $
    "EF" (t, "el") = "EF"_"국가" (t_0, "el") (I_"PH" (t)) / (I_"PH" (t_0)), quad I_"PH" (t) = (C_"PH" (t)) / (Q_"el,gen" (t) + 11.63 Q_"ht,gen" (t))
  $ <eq:ef-b>
  $C_"PH"$는 발전·열생산 배출량(`A1.14`), $Q_"el,gen"$은 총발전량(TWh, `A1.11`), $Q_"ht,gen"$은 열생산량(Mtoe, `A1.12`)이다.
  지수는 2050년 약 0.37이다.
  연료와 열은 고정 계수를 쓴다.
- *성능 저하율* $R_"deg"$($-0.05$--0).
  2050년 평균 코호트 연령이 약 13년이라 효과가 절반 가까이 줄어드는, 영향이 큰 가정이다.
- *신축 물량*: 자료 출처(공공·민간 구분 자료), 평균 기간(5·10·15년), 허가 대 준공 기준
- *허가–준공 시차* $n_"lag"$, *실사용 보정계수* $k_"use"$
- *개보수*: 연간 개보수 비율 $r_"retrofit/yr"$, 기준 연수 $n_"age"$, 대상 비중 $r_"aged"$의 경로(고정 대 노후화 반영), $k_"aged"$, $r_"regulated"$, 태양광 포함 여부, 멸실률

#pagebreak(weak: true)

#heading(numbering: none)[
  부록.
  상향식 산정과의 등가성
]

$C_"REF" = Q "EF"$와 @eq:q-new 를 @eq:saving-new 에 대입하면 다음과 같다(에너지원 $f$, 유형 $b$).

$
  C_"REF" n_"new" q_"new" R^p_"avg"
  = (Q "EF") n_"new" (A_"new" e_"base") / Q R^p_"avg"
  = A_"new,cum" e_"base" "EF" R^p_"avg"
$ <eq:equiv>

즉 곱셈식은 "면적 × 원단위 × 배출계수 × 변화율"의 상향식 계산과 수학적으로 같고, KEEI 수요 $Q$는 약분된다.
신축 변화량에 KEEI 전망이 영향을 주는 경로는 $n_"new"$(재고 지수) 하나뿐이다.
개보수 변화량(@eq:saving-retrofit)은 이와 달리 상향식 계산으로 바뀌지 않고, KEEI 기준 배출량에 비례한다.
재고 지수를 1로 고정할 때와 비교한 2050년 $n_"new"$ 차이는 비주거 약 13%, 주거 수 %이다.
신축 변화량의 불확실성은 주로 신축 물량, 변화율, 성능 저하율에서 생긴다.
계산 시트에는 상향식 검증 열을 두어 두 값이 일치하는지 확인한다.
