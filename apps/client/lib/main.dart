import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/theme.dart';
import 'app/strings.dart';
import 'features/keys/domain/vless_uri.dart';
import 'shared/widgets/aura_button.dart';

void main() => runApp(const MostVpnApp());

/// Presentation state only. Credentials stay in memory until the app closes.
class ClientViewModel extends ChangeNotifier {
  bool english = false;
  int tab = 0;
  String selected = 'FI';
  final List<String> keys = [];
  void language(bool value) {
    english = value;
    notifyListeners();
  }

  void navigate(int value) {
    tab = value;
    notifyListeners();
  }

  void select(String value) {
    selected = value;
    tab = 0;
    notifyListeners();
  }

  bool addKey(String raw) {
    final value = raw.trim();
    if (!VlessUri.isPlausible(value)) return false;
    if (!keys.contains(value)) keys.add(value);
    notifyListeners();
    return true;
  }

  void removeKey(int index) {
    keys.removeAt(index);
    notifyListeners();
  }
}

class MostVpnApp extends StatefulWidget {
  const MostVpnApp({super.key});
  @override
  State<MostVpnApp> createState() => _MostVpnAppState();
}

class _MostVpnAppState extends State<MostVpnApp> {
  final model = ClientViewModel();
  Timer? timer;
  bool splash = true;
  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MOSTVPN',
    debugShowCheckedModeBanner: false,
    theme: mostTheme(),
    home: splash
        ? MostSplash(english: model.english)
        : AnimatedBuilder(
            animation: model,
            builder: (_, __) => MostHome(model: model),
          ),
  );
}

class MostSplash extends StatelessWidget {
  const MostSplash({super.key, required this.english});
  final bool english;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.forest,
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.landscape_rounded, color: Palette.gold, size: 76),
            const SizedBox(height: 14),
            const Text(
              'MOSTVPN',
              style: TextStyle(
                color: Palette.cream,
                fontSize: 30,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              english ? 'Reliable connection' : 'Надёжное соединение',
              style: const TextStyle(color: Color(0xFFC3D4C8)),
            ),
            const SizedBox(height: 30),
            const SizedBox(
              width: 50,
              child: LinearProgressIndicator(
                color: Palette.sage,
                backgroundColor: Palette.deep,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class MostHome extends StatefulWidget {
  const MostHome({super.key, required this.model});
  final ClientViewModel model;
  @override
  State<MostHome> createState() => _MostHomeState();
}

class _MostHomeState extends State<MostHome> {
  static const locations = [
    ('FI', 'Финляндия', 'Finland', 'Хельсинки', 'Helsinki'),
    ('DE', 'Германия', 'Germany', 'Франкфурт', 'Frankfurt'),
    ('NL', 'Нидерланды', 'Netherlands', 'Амстердам', 'Amsterdam'),
    ('SE', 'Швеция', 'Sweden', 'Стокгольм', 'Stockholm'),
  ];
  UiStrings get s => UiStrings(widget.model.english);
  String country((String, String, String, String, String) c) =>
      widget.model.english ? c.$3 : c.$2;
  String city((String, String, String, String, String) c) =>
      widget.model.english ? c.$5 : c.$4;
  void unavailable() =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.unavailable)));

  void showKeySheet() {
    final controller = TextEditingController();
    bool obscure = true;
    bool invalid = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
            ),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.keyTitle,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: controller,
                        obscureText: obscure,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'VLESS',
                          hintText: 'vless://uuid@server:443',
                          errorText: invalid
                              ? (widget.model.english
                                    ? 'Check the VLESS link'
                                    : 'Проверьте ссылку VLESS')
                              : null,
                          suffixIcon: IconButton(
                            tooltip: widget.model.english
                                ? 'Show or hide'
                                : 'Показать или скрыть',
                            icon: Icon(
                              obscure ? Icons.visibility : Icons.visibility_off,
                            ),
                            onPressed: () => update(() => obscure = !obscure),
                          ),
                        ),
                        onChanged: (_) => update(() => invalid = false),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          if (!sheetContext.mounted) return;
                          controller.text = clip?.text ?? '';
                          update(() => invalid = false);
                        },
                        icon: const Icon(Icons.content_paste),
                        label: Text(s.paste),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.model.english
                            ? 'Saved only for this session. A VPN tunnel is not configured.'
                            : 'Хранится только до закрытия приложения. VPN-туннель не настроен.',
                        style: const TextStyle(
                          color: Palette.green,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () {
                          if (widget.model.addKey(controller.text))
                            Navigator.pop(sheetContext);
                          else
                            update(() => invalid = true);
                        },
                        child: Text(s.add),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  Widget brand({bool light = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.landscape_rounded, color: Palette.gold, size: 30),
      const SizedBox(width: 8),
      Text(
        'MOSTVPN',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: light ? Palette.cream : Palette.ink,
        ),
      ),
    ],
  );
  Widget langButton({bool light = false}) => PopupMenuButton<bool>(
    tooltip: widget.model.english ? 'Language' : 'Язык',
    onSelected: widget.model.language,
    itemBuilder: (_) => const [
      PopupMenuItem(value: false, child: Text('Русский')),
      PopupMenuItem(value: true, child: Text('English')),
    ],
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Text(
        widget.model.english ? 'EN ▾' : 'RU ▾',
        style: TextStyle(
          color: light ? Palette.cream : Palette.green,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
  Widget locationTile(
    (String, String, String, String, String) c, {
    bool dark = false,
  }) => Material(
    color: dark ? Palette.deep : Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.asset(
          'assets/flags/${c.$1.toLowerCase()}.png',
          width: 36,
          height: 28,
          fit: BoxFit.cover,
        ),
      ),
      title: Text(
        country(c),
        style: TextStyle(
          color: dark ? Palette.cream : Palette.ink,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        city(c),
        style: TextStyle(color: dark ? Palette.sage : Palette.green),
      ),
      trailing: Icon(
        widget.model.selected == c.$1
            ? Icons.check_circle
            : Icons.chevron_right,
        color: Palette.emerald,
      ),
      onTap: () => widget.model.select(c.$1),
    ),
  );
  Widget home({bool dark = true}) {
    final c = locations.firstWhere((e) => e.$1 == widget.model.selected);
    final w = MediaQuery.sizeOf(context).width;
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: dark ? 24 : 20, vertical: 14),
      children: [
        Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: dark ? Palette.deep : Palette.card,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Text(
                '◇  ${s.disconnected}',
                style: TextStyle(color: dark ? Palette.cream : Palette.green),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: AuraButton(
            label: s.unavailable,
            size: dark && w < 350 ? 188 : 240,
            onTap: unavailable,
          ),
        ),
        Center(
          child: Text(
            s.disconnected,
            style: TextStyle(
              color: dark ? Palette.cream : Palette.ink,
              fontSize: 23,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.unavailable,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: dark ? Palette.sage : Palette.green,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 26),
        locationTile(c, dark: dark),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: showKeySheet,
            style: OutlinedButton.styleFrom(
              foregroundColor: dark ? Palette.cream : Palette.green,
              side: const BorderSide(color: Palette.sage),
            ),
            icon: const Icon(Icons.add),
            label: Text(s.addKey),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          s.demo,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Palette.sage, fontSize: 12),
        ),
      ],
    );
  }

  Widget locationList({bool dark = false}) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        s.locations,
        style: TextStyle(
          fontSize: 23,
          color: dark ? Palette.cream : Palette.ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 16),
      for (final c in locations)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: locationTile(c, dark: dark),
        ),
    ],
  );
  Widget keyList({bool dark = false}) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        s.keys,
        style: TextStyle(
          fontSize: 23,
          color: dark ? Palette.cream : Palette.ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 18),
      if (widget.model.keys.isEmpty)
        Text(
          s.empty,
          style: TextStyle(color: dark ? Palette.sage : Palette.green),
        ),
      for (var i = 0; i < widget.model.keys.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.key, color: Palette.green),
              title: Text('VLESS ${i + 1}'),
              subtitle: Text(
                widget.model.english
                    ? 'Session only · disconnected'
                    : 'Только в этой сессии · не подключено',
              ),
              trailing: IconButton(
                tooltip: widget.model.english ? 'Remove' : 'Удалить',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => widget.model.removeKey(i),
              ),
            ),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: showKeySheet,
        icon: const Icon(Icons.add),
        label: Text(s.addKey),
      ),
      const SizedBox(height: 16),
      Text(
        s.demo,
        style: TextStyle(color: dark ? Palette.sage : Palette.green),
      ),
    ],
  );
  Widget settings({bool dark = false}) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        s.settings,
        style: TextStyle(
          fontSize: 23,
          color: dark ? Palette.cream : Palette.ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 18),
      ListTile(
        title: Text(
          widget.model.english ? 'Language' : 'Язык',
          style: TextStyle(color: dark ? Palette.cream : Palette.ink),
        ),
        trailing: langButton(light: dark),
      ),
      const Divider(),
      ListTile(
        title: Text(
          s.privacy,
          style: TextStyle(color: dark ? Palette.cream : Palette.ink),
        ),
        subtitle: Text(s.demo, style: const TextStyle(color: Palette.sage)),
      ),
    ],
  );
  Widget content({required bool dark}) => switch (widget.model.tab) {
    1 => locationList(dark: dark),
    2 => keyList(dark: dark),
    3 => settings(dark: dark),
    _ => home(dark: dark),
  };
  Widget mobile() => Scaffold(
    backgroundColor: Palette.forest,
    appBar: AppBar(
      backgroundColor: Palette.forest,
      toolbarHeight: 70,
      title: brand(light: true),
      actions: [langButton(light: true), const SizedBox(width: 12)],
    ),
    body: SafeArea(top: false, child: content(dark: true)),
    bottomNavigationBar: NavigationBar(
      height: 72,
      backgroundColor: Palette.deep,
      indicatorColor: Palette.green,
      selectedIndex: widget.model.tab,
      onDestinationSelected: widget.model.navigate,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined, color: Palette.cream),
          label: s.home,
        ),
        NavigationDestination(
          icon: const Icon(Icons.location_on_outlined, color: Palette.cream),
          label: s.locations,
        ),
        NavigationDestination(
          icon: const Icon(Icons.key_outlined, color: Palette.cream),
          label: s.keys,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined, color: Palette.cream),
          label: s.settings,
        ),
      ],
    ),
  );
  Widget desktop() => Scaffold(
    body: Row(
      children: [
        Container(
          width: 220,
          color: Palette.forest,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: brand(light: true),
                ),
                for (final (index, label, icon) in [
                  (0, s.home, Icons.home_outlined),
                  (1, s.locations, Icons.location_on_outlined),
                  (2, s.keys, Icons.key_outlined),
                  (3, s.settings, Icons.settings_outlined),
                ])
                  ListTile(
                    leading: Icon(icon, color: Palette.cream),
                    title: Text(
                      label,
                      style: const TextStyle(color: Palette.cream),
                    ),
                    selected: widget.model.tab == index,
                    selectedTileColor: Palette.green,
                    onTap: () => widget.model.navigate(index),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Container(
                height: 72,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      [
                        s.home,
                        s.locations,
                        s.keys,
                        s.settings,
                      ][widget.model.tab],
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    langButton(),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Card(
                      margin: const EdgeInsets.all(20),
                      clipBehavior: Clip.antiAlias,
                      child: content(dark: false),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => box.maxWidth < 600 ? mobile() : desktop(),
  );
}
