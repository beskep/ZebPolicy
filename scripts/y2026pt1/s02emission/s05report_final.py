"""2026-12 최종보고 분석."""

import functools
from dataclasses import KW_ONLY, dataclass
from typing import Literal

import matplotlib.pyplot as plt
import numpy as np
import polars as pl
import structlog
from cyclopts.config import Toml
lazy import cmap
lazy import seaborn.objects as so
lazy import ultraplot as uplt
lazy from matplotlib.figure import Figure

from zeb.cli import App
lazy from zeb.y2026.config import Paths

app = App(
    config=Toml(
        'env.toml',
        root_keys='2026',
        allow_unknown=True,
        use_commands_as_keys=False,
    )
)
logger = structlog.stdlib.get_logger()


@dataclass
class _Command:
    _: KW_ONLY
    paths: Paths


@app.command
@dataclass
class KeeiEmission(_Command):
    figsize: tuple[float, float] = (18, 8)

    def __call__(self):
        cmap.register_mpl('tol:bright_alt')

        data = pl.read_parquet(self.paths.quantity.outlook / '02.emission.parquet')
        sectors = ('비주거', '주거')

        uplt.rc['font.smallsize'] = 'med-large'
        uplt.rc['font.largesize'] = 'large'
        uplt.rc['mathtext.fontset'] = 'custom'
        fig, axes = uplt.subplots(nrows=1, ncols=2, sharey='limits')

        for (sector, source), sub in data.group_by(
            'sector', 'source', maintain_order=True
        ):
            ax = axes[sectors.index(sector)]
            ax.plot(
                sub['year'], sub['emission__MtCO2'], label=source, lw=2.5, alpha=0.8
            )

        for sector, ax in zip(sectors, axes, strict=True):
            ax.format(
                title=f'{sector} 부문 온실가스 배출 전망',
                xlabel='',
                ylabel=r'배출량 [$\mathrm{MtCO_2}$]',
            )
            ax.legend(ncols=2)
            ax.set_ylim(0)

        fig.set_size_inches(self.figsize[0] / 2.54, self.figsize[1] / 2.54)
        fig.save(self.paths.quantity.outlook / '02.emission.presentation.png')


@app.command
class Scenario(_Command):
    # zeb-scenario에서 계산한 결과 시각화
    figsize: tuple[float, float] = (18, 15)

    @functools.cached_property
    def root(self):
        return self.paths.scenario

    @functools.cached_property
    def data(self):
        return (
            pl
            .scan_parquet(self.root / 'summary.parquet')
            .with_columns(
                pl.col('scope').replace_strict({
                    'Direct': '직접 배출',
                    'Indirect': '간접 배출',
                    'PV': 'PV 발전',
                })
            )
            .collect()
        )

    def panel_by_scope(self, action: Literal['new', 'retrofit']):
        value = 'ΔC-ΔC_base'
        data = (
            self.data
            .filter(
                pl.col('action') == action,
                pl.col('scenario') != '기본',
            )
            .group_by('year', 'scope', 'scenario', maintain_order=True)
            .agg(-pl.sum(value).truediv(1000))  # MtCO2
        )

        fig = Figure(figsize=(*self.figsize, 'cm'))
        (
            so
            .Plot(data.to_pandas(), x='year', y=value, color='scenario')
            .facet(row='scope')
            .add(so.Line(alpha=0.75, linewidth=3.2))
            .scale(x=so.Continuous().label(like='.0f'))
            .label(x='', y='추가 감축량 [$MtCO_2$]', color='')
            .layout(size=tuple(np.array(self.figsize) / 2.54))
            .on(fig)
            .plot()
        )

        legend = fig.legends[0]
        legend.set_loc('upper left')
        legend.set_bbox_to_anchor(
            (0.02, 0.98),
            transform=fig.axes[0].transAxes,
        )

        fig.savefig(self.root / f'01.scope_{action}.png')

    def __call__(self):
        plt.rcParams['mathtext.fontset'] = 'custom'
        so.Plot.config.theme.update(**plt.rcParams)

        self.panel_by_scope('new')
        self.panel_by_scope('retrofit')

        pl.Config.set_tbl_cols(20)
        return self.data


if __name__ == '__main__':
    app()
