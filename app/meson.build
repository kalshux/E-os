project('e-os-app', 'c', version: '0.1', license: 'MIT',
        default_options: ['warning_level=2', 'c_std=gnu11'])

deps = [
  dependency('gtk4', version: '>= 4.12'),
  dependency('libadwaita-1', version: '>= 1.4'),
  dependency('vte-2.91-gtk4', version: '>= 0.72'),
]

executable('e-ultra-app', 'src/main.c', dependencies: deps, install: true)

datadir = get_option('datadir')
install_data('data/io.github.kalshux.EUltra.desktop', install_dir: datadir / 'applications')
install_data('data/io.github.kalshux.EUltra.svg', install_dir: datadir / 'icons/hicolor/scalable/apps')
install_data('data/io.github.kalshux.EUltra.metainfo.xml', install_dir: datadir / 'metainfo')
