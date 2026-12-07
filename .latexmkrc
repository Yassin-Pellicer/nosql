$pdf_mode = 4;                     # lualatex
$out_dir   = '_build';             # no ensuciar el directorio fuente
$aux_dir   = '_build';
$do_cd     = 1;                    # ejecutar lualatex dentro del dir del .tex
$lualatex  = 'lualatex -synctex=0 %O %S';
