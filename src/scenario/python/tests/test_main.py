import polars as pl

from zeb.main import app


def test_cli(tmp_path):
    total = app(['--output', str(tmp_path)], result_action='return_value')

    for name in ['new', 'retrofit', 'summary']:
        assert (tmp_path / f'{name}.csv').exists()

    summary = pl.read_csv(tmp_path / 'summary.csv')
    labels = summary.select(pl.format('{}/{}', 'action', 'scenario')).to_series()
    assert set(total.columns) == {'year', *labels}
    assert total.height == summary['year'].n_unique()
