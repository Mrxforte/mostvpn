import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'app/theme.dart';
import 'app/strings.dart';
import 'shared/widgets/aura_button.dart';
import 'features/keys/domain/vless_uri.dart';

void main() => runApp(const MostVpnApp());

class MostVpnApp extends StatefulWidget {
  const MostVpnApp({super.key});
  @override State<MostVpnApp> createState() => _MostVpnAppState();
}
class _MostVpnAppState extends State<MostVpnApp> {
  bool english = false;
  bool splash = true;
  Timer? startup;
  @override void initState() { super.initState(); startup = Timer(const Duration(milliseconds: 800), () { if (mounted) setState(() => splash = false); }); }
  @override void dispose() { startup?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'MOSTVPN', debugShowCheckedModeBanner: false, theme: mostTheme(),
    home: splash ? const MostSplash() : MostHome(english: english, toggleLanguage: () => setState(() => english = !english)),
  );
}

class MostSplash extends StatelessWidget {
  const MostSplash({super.key});
  @override Widget build(BuildContext context) => Scaffold(backgroundColor: Palette.forest, body: SafeArea(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.landscape_rounded, color: Palette.gold, size: 72),
    const SizedBox(height: 12),
    const Text('MOSTVPN', style: TextStyle(color: Palette.cream, fontSize: 28, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    const Text('Надёжное соединение', style: TextStyle(color: Color(0xFFC3D4C8), fontSize: 14)),
    const SizedBox(height: 28),
    const SizedBox(width: 42, child: LinearProgressIndicator(color: Palette.sage, backgroundColor: Palette.deep)),
  ]))));
}

class MostHome extends StatefulWidget {
  const MostHome({super.key, required this.english, required this.toggleLanguage});
  final bool english;
  final VoidCallback toggleLanguage;
  @override State<MostHome> createState() => _MostHomeState();
}
class _MostHomeState extends State<MostHome> {
  int tab = 0;
  String selected = 'FI';
  UiStrings get s => UiStrings(widget.english);
  static const locations = [('FI', 'Финляндия', 'Finland', 'Хельсинки', 'Helsinki'), ('DE', 'Германия', 'Germany', 'Франкфурт', 'Frankfurt'), ('NL', 'Нидерланды', 'Netherlands', 'Амстердам', 'Amsterdam'), ('SE', 'Швеция', 'Sweden', 'Стокгольм', 'Stockholm')];
  String country((String,String,String,String,String) c) => widget.english ? c.$3 : c.$2;
  String city((String,String,String,String,String) c) => widget.english ? c.$5 : c.$4;
  void unavailable() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.unavailable)));
  void showKeySheet() {
    final controller = TextEditingController();
    bool obscure = true;
    showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Palette.cream, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (context) => StatefulBuilder(builder: (context, update) => Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: Text(s.keyTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))]),
        const SizedBox(height: 16), TextField(controller: controller, obscureText: obscure, autocorrect: false, enableSuggestions: false, decoration: InputDecoration(labelText: 'VLESS', hintText: 'vless://••••', suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility : Icons.visibility_off), onPressed: () => update(() => obscure = !obscure))), onChanged: (_) => update(() {})),
        const SizedBox(height: 12), Wrap(spacing: 8, children: [OutlinedButton.icon(onPressed: () async { final clip = await Clipboard.getData(Clipboard.kTextPlain); if (!context.mounted) return; controller.text = clip?.text ?? ''; update(() {}); }, icon: const Icon(Icons.content_paste), label: Text(s.paste)), OutlinedButton.icon(onPressed: null, icon: const Icon(Icons.qr_code_scanner), label: Text(s.scan))]),
        const SizedBox(height: 8), Text(VlessUri.isPlausible(controller.text) ? s.importUnavailable : s.demo, style: const TextStyle(color: Palette.green)),
        const SizedBox(height: 14), FilledButton(onPressed: null, child: Text(s.add)),
      ])))),
    ));
  }
  Widget brand({bool light = false}) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.landscape_rounded, color: Palette.gold, size: 30), const SizedBox(width: 8), Text('MOSTVPN', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: light ? Palette.cream : Palette.ink))]);
  Widget langButton({bool light = false}) => OutlinedButton(onPressed: widget.toggleLanguage, style: OutlinedButton.styleFrom(foregroundColor: light ? Palette.cream : Palette.green, side: BorderSide(color: light ? Palette.sage : Palette.border)), child: Text(widget.english ? 'English' : 'Русский'));
  Widget locationTile((String,String,String,String,String) c, {bool dark = false}) => Material(color: dark ? Palette.deep : Colors.white, borderRadius: BorderRadius.circular(14), child: ListTile(
    leading: ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.asset('assets/flags/${c.$1.toLowerCase()}.png', width: 36, height: 28, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Text(c.$1))),
    title: Text(country(c), style: TextStyle(color: dark ? Palette.cream : Palette.ink, fontWeight: FontWeight.w600)), subtitle: Text(city(c), style: TextStyle(color: dark ? Palette.sage : Palette.green)), trailing: Icon(selected == c.$1 ? Icons.check_circle : Icons.chevron_right, color: Palette.emerald),
    onTap: () => setState(() { selected = c.$1; tab = 0; }),
  ));
  Widget mobileHome() { final c = locations.firstWhere((e) => e.$1 == selected); return SingleChildScrollView(child: Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8), decoration: BoxDecoration(color: Palette.deep, borderRadius: BorderRadius.circular(28)), child: Text('◇  ${s.disconnected}', style: const TextStyle(color: Palette.cream)))),
    const SizedBox(height: 12), Center(child: AuraButton(label: s.unavailable, size: MediaQuery.sizeOf(context).width < 350 ? 188 : 240, onTap: unavailable)),
    Center(child: Text(s.disconnected, style: const TextStyle(color: Palette.cream, fontSize: 23, fontWeight: FontWeight.w700))),
    const SizedBox(height: 8), Center(child: Text(s.unavailable, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC3D4C8), fontSize: 13))),
    const SizedBox(height: 24), locationTile(c, dark: true), const SizedBox(height: 14),
    SizedBox(height: 52, child: OutlinedButton.icon(onPressed: showKeySheet, style: OutlinedButton.styleFrom(foregroundColor: Palette.cream, side: const BorderSide(color: Palette.sage)), icon: const Icon(Icons.add), label: Text(s.addKey))),
    const SizedBox(height: 12), Text(s.demo, textAlign: TextAlign.center, style: const TextStyle(color: Palette.sage, fontSize: 12)),
  ]))); }
  Widget locationList({bool dark = false}) => ListView(padding: const EdgeInsets.all(16), children: [Text(s.locations, style: TextStyle(fontSize: 22, color: dark ? Palette.cream : Palette.ink, fontWeight: FontWeight.bold)), const SizedBox(height: 14), for (final c in locations) Padding(padding: const EdgeInsets.only(bottom: 9), child: locationTile(c, dark: dark))]);
  Widget settings({bool dark = false}) => ListView(padding: const EdgeInsets.all(20), children: [Text(s.settings, style: TextStyle(fontSize: 22, color: dark ? Palette.cream : Palette.ink, fontWeight: FontWeight.bold)), const SizedBox(height: 18), ListTile(title: Text(widget.english ? 'Language' : 'Язык', style: TextStyle(color: dark ? Palette.cream : Palette.ink)), trailing: langButton(light: dark)), ListTile(title: Text(s.privacy, style: TextStyle(color: dark ? Palette.cream : Palette.ink)), subtitle: Text(s.demo, style: const TextStyle(color: Palette.sage)))]);
  Widget mobile() => Scaffold(backgroundColor: Palette.forest, appBar: AppBar(backgroundColor: Palette.forest, toolbarHeight: 70, title: brand(light: true), actions: [langButton(light: true), const SizedBox(width: 16)]), body: switch(tab){0=>mobileHome(),1=>locationList(dark: true),_=>settings(dark: true)}, bottomNavigationBar: NavigationBar(backgroundColor: Palette.deep, indicatorColor: Palette.green, selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab=v), destinations: [NavigationDestination(icon: const Icon(Icons.home_outlined,color: Palette.cream),label:s.home), NavigationDestination(icon: const Icon(Icons.location_on_outlined,color: Palette.cream),label:s.locations), NavigationDestination(icon: const Icon(Icons.settings_outlined,color: Palette.cream),label:s.settings)]));
  Widget desktop() { final c = locations.firstWhere((e) => e.$1==selected); return Scaffold(body: Row(children: [
    Container(width:220,color:Palette.forest,child: SafeArea(child: Column(children:[Padding(padding:const EdgeInsets.all(24),child:brand(light:true)), for(final (index,label,icon) in [(0,s.home,Icons.home_outlined),(1,s.locations,Icons.location_on_outlined),(2,s.keys,Icons.key_outlined),(3,s.settings,Icons.settings_outlined)]) ListTile(leading:Icon(icon,color:Palette.cream),title:Text(label,style:const TextStyle(color:Palette.cream)),selected:tab==index,selectedTileColor:Palette.green,onTap:()=>setState(()=>tab=index))]))),
    Expanded(child: Column(children:[Container(height:72,padding:const EdgeInsets.symmetric(horizontal:32),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text([s.home,s.locations,s.keys,s.settings][tab],style:const TextStyle(fontSize:20,fontWeight:FontWeight.w700)),langButton()])),Expanded(child: switch(tab){1=>locationList(),2=>Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(s.empty),const SizedBox(height:20),FilledButton(onPressed:showKeySheet,child:Text(s.addKey))])),3=>settings(),_=>SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(32),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1100),child:LayoutBuilder(builder:(context,box)=>Wrap(spacing:24,runSpacing:24,children:[
      SizedBox(width:box.maxWidth>=850?box.maxWidth-364:box.maxWidth,child:Card(child:Padding(padding:const EdgeInsets.all(26),child:Column(children:[Text('◇  ${s.disconnected}',style:const TextStyle(color:Palette.green)),AuraButton(label:s.unavailable,size:280,onTap:unavailable),Text(s.disconnected,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(s.unavailable,textAlign:TextAlign.center),const SizedBox(height:24),locationTile(c)])))),
      SizedBox(width:box.maxWidth>=850?340:box.maxWidth,child:Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(s.locations,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),const SizedBox(height:16),for(final item in locations) Padding(padding:const EdgeInsets.only(bottom:8),child:locationTile(item)),const SizedBox(height:12),FilledButton.icon(onPressed:showKeySheet,icon:const Icon(Icons.add),label:Text(s.addKey))]))))
    ]))))))})]))
  ])); }
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => box.maxWidth < 600 ? mobile() : desktop());
}
