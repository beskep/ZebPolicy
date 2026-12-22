from dataclasses import dataclass
lazy from pathlib import Path

import polars as pl
import ultraplot as uplt

ax: uplt.Axes

PALETTE = (
    '#4477AA',
    '#EE6677',
    '#228833',
    '#CCBB44',
    '#66CCEE',
    '#AA3377',
    '#BBBBBB',
    '#000000',
)
LINESTYLES = ['-', '--', ':', '-.']

uplt.rc.load('config/.ultraplotrc')


@dataclass(frozen=True)
class EmissionPlot:
    """한 액션(신축 또는 개수)의 시나리오별 결과 그래프."""

    summary: pl.DataFrame  # Summary.calculate() 중 한 액션
    output: Path
    action: str  # 저장 파일 이름 접두사

    baseline: str = '기본'

    # 부문별 배출량 변화량
    def change_by_sector(
        self,
        col: str = 'sector',
        hue: str = 'scenario',
        style: str = 'scope',
    ):
        data = self.summary

        col_levels = data[col].unique(maintain_order=True).to_list()
        hue_levels = data[hue].unique(maintain_order=True).to_list()
        style_levels = data[style].unique(maintain_order=True).to_list()

        palette = {h: PALETTE[i % len(PALETTE)] for i, h in enumerate(hue_levels)}
        linestyles = {
            s: LINESTYLES[i % len(LINESTYLES)] for i, s in enumerate(style_levels)
        }

        fig, axs = uplt.subplots(ncols=len(col_levels), sharex=True, sharey=True)

        for (c,), panel in data.group_by(col, maintain_order=True):
            ax = axs[col_levels.index(c)]
            for (h, s), g in panel.group_by([hue, style], maintain_order=True):
                ax.plot(
                    g['year'],
                    g['ΔC'],
                    color=palette[h],
                    linestyle=linestyles[s],
                    alpha=0.8,
                )

        fig.format(collabels=col_levels, ylabel=r'$\Delta C\ [ktCO_2]$')

        fig.entrylegend(
            [{'label': k, 'color': v} for k, v in palette.items()],
            line=True,
            markersize=0,
            title=hue,
            loc='bottom',
            col=1,
        )
        fig.entrylegend(
            [{'label': k, 'linestyle': v} for k, v in linestyles.items()],
            line=True,
            markersize=0,
            color='gray',
            title=style,
            loc='bottom',
            col=2,
        )

        return fig

    # scope별 (+ 합계) 지표
    def by_scope(self, value: str, ylabel: str, *, baseline: bool):
        data = self.summary
        if not baseline:
            data = data.filter(pl.col('scenario') != self.baseline)

        data = (
            pl
            .concat([data, data.with_columns(pl.lit('Sum').alias('scope'))])
            .group_by(['scenario', 'scope', 'year'], maintain_order=True)
            .agg(pl.sum(value))
        )

        fig, axes = uplt.subplots(
            nrows=2, ncols=2, sharex=True, sharey='all', refaspect=4 / 3
        )

        lines = []
        for ax, scope in zip(axes, ('Direct', 'Indirect', 'PV', 'Sum'), strict=True):
            panel = data.filter(pl.col('scope') == scope)
            for (scenario,), d in panel.group_by('scenario', maintain_order=True):
                ls = ax.plot(d['year'], d[value], label=scenario, alpha=0.8)

                if scope == 'Sum':
                    lines.extend(ls)

            ax.format(title=scope, ylabel=ylabel)

        fig.legend(lines, ncols=1)

        return fig

    def __call__(self):
        # 기존 등급 대비 배출량 변화량
        fig = self.change_by_sector()
        fig.savefig(self.output / f'{self.action}_change_by_sector.png')

        # 기준 시나리오 대비 배출량 변화량
        fig = self.by_scope(
            value='ΔC-ΔC_base', ylabel=r'$\Delta C - \Delta C_{base}$', baseline=False
        )
        fig.savefig(self.output / f'{self.action}_change_vs_baseline.png')

        # KEEI 전망 대비 배출량 변화율
        fig = self.by_scope(
            value='ΔC/C_REF', ylabel=r'$\Delta C / C_{REF}$', baseline=True
        )
        fig.savefig(self.output / f'{self.action}_change_ratio_to_reference.png')
