import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../theme/app_theme.dart';

IconData iconeDoTipo(TipoOperacao tipo) => switch (tipo) {
  TipoOperacao.deposito => Icons.south_west_rounded,
  TipoOperacao.saque => Icons.north_east_rounded,
  TipoOperacao.transferencia => Icons.swap_horiz_rounded,
};

Color corDoTipo(TipoOperacao tipo) => switch (tipo) {
  TipoOperacao.deposito => AppColors.mint,
  TipoOperacao.saque => AppColors.amber,
  TipoOperacao.transferencia => AppColors.violet,
};

Color fundoDoTipo(TipoOperacao tipo) => switch (tipo) {
  TipoOperacao.deposito => AppColors.mintSoft,
  TipoOperacao.saque => AppColors.amberSoft,
  TipoOperacao.transferencia => AppColors.violetSoft,
};

(Color, Color) coresDoEstado(EstadoOperacao estado) => switch (estado) {
  EstadoOperacao.pendente => (AppColors.amber, AppColors.amberSoft),
  EstadoOperacao.sincronizando => (AppColors.blue, AppColors.blueSoft),
  EstadoOperacao.revisar => (AppColors.red, AppColors.redSoft),
};

IconData iconeDoEstado(EstadoOperacao estado) => switch (estado) {
  EstadoOperacao.pendente => Icons.schedule_rounded,
  EstadoOperacao.sincronizando => Icons.sync_rounded,
  EstadoOperacao.revisar => Icons.error_outline_rounded,
};
