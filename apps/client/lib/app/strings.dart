class UiStrings {
  const UiStrings(this.english);
  final bool english;
  String get home => english ? 'Home' : 'Главная';
  String get locations => english ? 'Locations' : 'Локации';
  String get keys => english ? 'Keys' : 'Ключи';
  String get settings => english ? 'Settings' : 'Настройки';
  String get disconnected => english ? 'Disconnected' : 'Не подключено';
  String get unavailable => english ? 'Server not configured. Connection is unavailable.' : 'Сервер не настроен. Подключение пока недоступно.';
  String get change => english ? 'Change' : 'Сменить';
  String get addKey => english ? 'Add key' : 'Добавить ключ';
  String get keyTitle => english ? 'Add VLESS key' : 'Добавить ключ VLESS';
  String get paste => english ? 'Paste' : 'Вставить';
  String get scan => english ? 'Scan QR' : 'Сканировать QR';
  String get add => english ? 'Add' : 'Добавить';
  String get auto => english ? 'Auto-select' : 'Автовыбор';
  String get demo => english ? 'UI demo · no VPN tunnel' : 'Демо интерфейса · VPN не подключён';
  String get importUnavailable => english ? 'Import is not yet available' : 'Импорт пока недоступен';
  String get empty => english ? 'No keys added yet' : 'Ключи ещё не добавлены';
  String get search => english ? 'Search locations' : 'Поиск локации';
  String get privacy => english ? 'About and privacy' : 'О приложении и конфиденциальность';
  String get finnish => english ? 'Finland' : 'Финляндия';
  String get helsinki => english ? 'Helsinki' : 'Хельсинки';
}
