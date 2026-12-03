import 'package:intl/intl.dart';

final _money = NumberFormat.decimalPattern('vi');
final _hm = DateFormat('HH:mm');

String formatMoney(int v) => '${_money.format(v)}đ';
String formatTime(DateTime t) => _hm.format(t);
