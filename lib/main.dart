import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const SalesApp());

const bg = Color(0xFFF4F7F2);
const green = Color(0xFF1A2519);
const lightGreen = Color(0xFFABC8A3);

class SaleEntry {
  final String id;
  final DateTime date;
  final Map<String, double> values;
  SaleEntry(this.id, this.date, this.values);
  Map<String, dynamic> toJson() => {'id': id, 'date': date.toIso8601String(), 'values': values};
  factory SaleEntry.fromJson(Map<String, dynamic> j) => SaleEntry(
    j['id'], DateTime.parse(j['date']),
    (j['values'] as Map).map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
  );
}

class SalesApp extends StatelessWidget {
  const SalesApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'متابع التارجت',
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: green, scaffoldBackgroundColor: bg,
      fontFamily: 'Roboto', appBarTheme: const AppBarTheme(backgroundColor: bg, foregroundColor: green)),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  double monthlyTarget = 100000, firstPercent = 40, secondPercent = 60;
  Map<String,double> targets = {'Mobile':40000,'Accessories':15000,'IT':20000,'Other':10000,'Mylo':10000,'Boxi':5000};
  List<SaleEntry> entries = [];
  int tab = 0;
  bool loaded = false;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      monthlyTarget = p.getDouble('monthlyTarget') ?? monthlyTarget;
      firstPercent = p.getDouble('firstPercent') ?? firstPercent;
      secondPercent = p.getDouble('secondPercent') ?? secondPercent;
      final t = p.getString('targets'); if (t != null) targets = (jsonDecode(t) as Map).map((k,v)=>MapEntry(k.toString(),(v as num).toDouble()));
      final e = p.getString('entries'); if (e != null) entries = (jsonDecode(e) as List).map((x)=>SaleEntry.fromJson(x)).toList();
      loaded = true;
    });
  }
  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('monthlyTarget', monthlyTarget); await p.setDouble('firstPercent', firstPercent);
    await p.setDouble('secondPercent', secondPercent); await p.setString('targets', jsonEncode(targets));
    await p.setString('entries', jsonEncode(entries.map((e)=>e.toJson()).toList()));
  }
  double get totalAchieved => entries.fold(0, (s,e)=>s+e.values.values.fold(0,(a,b)=>a+b));
  double achievedFor(String key) => entries.fold(0,(s,e)=>s+(e.values[key]??0));
  DateTime get monthStart => DateTime(DateTime.now().year, DateTime.now().month);
  double get mtd => entries.where((e)=>e.date.year==DateTime.now().year && e.date.month==DateTime.now().month).fold(0,(s,e)=>s+e.values.values.fold(0,(a,b)=>a+b));
  double get mtdTarget {
    final now=DateTime.now(); final days=DateTime(now.year,now.month+1,0).day;
    final elapsed=now.day.clamp(0,days);
    final firstDays=days<15?days:15;
    final firstTarget=monthlyTarget*firstPercent/100;
    final secondTarget=monthlyTarget*secondPercent/100;
    if(elapsed<=firstDays) return firstTarget*(elapsed/firstDays);
    return firstTarget + secondTarget*((elapsed-firstDays)/(days-firstDays));
  }
  String money(double n) => n.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'),(m)=>'${m[1]},');
  void snack(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));

  @override Widget build(BuildContext context) {
    if(!loaded) return const Scaffold(body:Center(child:CircularProgressIndicator()));
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: const Text('متابع التارجت',style:TextStyle(fontWeight:FontWeight.bold)), actions:[
        IconButton(onPressed: _settings, icon: const Icon(Icons.settings))
      ]),
      body: IndexedStack(index:tab,children:[_dashboard(),_sections(),_reports()]),
      floatingActionButton: tab==0 || tab==1 ? FloatingActionButton.extended(
        backgroundColor:green,foregroundColor:Colors.white,onPressed:_addSale,
        icon:const Icon(Icons.add),label:const Text('إضافة إنتاجية')) : null,
      bottomNavigationBar: NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const[
        NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'الرئيسية'),
        NavigationDestination(icon:Icon(Icons.pie_chart_outline),label:'الأقسام'),
        NavigationDestination(icon:Icon(Icons.analytics_outlined),label:'التقارير'),
      ]),
    ));
  }

  Widget _dashboard() {
    final pct=monthlyTarget==0?0:totalAchieved/monthlyTarget*100;
    return ListView(padding:const EdgeInsets.all(16),children:[
      _hero('التارجت الشهري',money(monthlyTarget)+' ج.م','المحقق: ${money(totalAchieved)} ج.م'),
      const SizedBox(height:12),
      Row(children:[
        Expanded(child:_metric('المحقق',money(totalAchieved),Icons.check_circle_outline)),
        const SizedBox(width:10),Expanded(child:_metric('المتبقي',money((monthlyTarget-totalAchieved).clamp(0,double.infinity)),Icons.hourglass_bottom)),
      ]),
      const SizedBox(height:10),
      _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('نسبة تحقيق التارجت',style:TextStyle(fontWeight:FontWeight.bold)),
        const SizedBox(height:8),LinearProgressIndicator(value:(pct/100).clamp(0,1),minHeight:10,borderRadius:BorderRadius.circular(8),color:green,backgroundColor:lightGreen),
        const SizedBox(height:6),Text('${pct.toStringAsFixed(1)}%')
      ])),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:_metric('MTD المحقق',money(mtd),Icons.today)),
        const SizedBox(width:10),Expanded(child:_metric('MTD المستهدف',money(mtdTarget),Icons.flag_outlined)),
      ]),
      const SizedBox(height:10),
      _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('تقسيمة الشهر',style:TextStyle(fontWeight:FontWeight.bold)),
        const SizedBox(height:10),
        _splitRow('أول 15 يوم',firstPercent,monthlyTarget*firstPercent/100),
        _splitRow('باقي الشهر',secondPercent,monthlyTarget*secondPercent/100),
      ])),
      const SizedBox(height:10),const Text('أداء الأقسام',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
      ...targets.keys.map((k)=>_sectionTile(k)),
      const SizedBox(height:80),
    ]);
  }
  Widget _hero(String title,String value,String subtitle)=>Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,style:const TextStyle(color:Colors.white70)),const SizedBox(height:8),
    Text(value,style:const TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.bold)),
    const SizedBox(height:4),Text(subtitle,style:const TextStyle(color:lightGreen)),
  ]));
  Widget _card(Widget child)=>Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),child:child);
  Widget _metric(String title,String value,IconData icon)=>_card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Icon(icon,color:green),const SizedBox(height:8),Text(title,style:const TextStyle(color:Colors.black54)),
    const SizedBox(height:4),FittedBox(child:Text(value,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17,color:green))),
  ]));
  Widget _splitRow(String name,double percent,double value)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[
    Expanded(child:Text(name)),Text('${percent.toStringAsFixed(0)}%  •  ${money(value)} ج.م',style:const TextStyle(fontWeight:FontWeight.w600))
  ]));
  Widget _sectionTile(String k) {
    final t=targets[k]??0, a=achievedFor(k), p=t==0?0:a/t;
    return _card(Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Column(children:[
      Row(children:[Expanded(child:Text(k,style:const TextStyle(fontWeight:FontWeight.bold))),Text('${(p*100).toStringAsFixed(1)}%')]),
      const SizedBox(height:8),LinearProgressIndicator(value:p.clamp(0.0,1.0).toDouble(),minHeight:7,borderRadius:BorderRadius.circular(8),color:green,backgroundColor:lightGreen),
      const SizedBox(height:6),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        Text('محقق ${money(a)}'),Text('تارجت ${money(t)}')
      ])
    ])));
  }

  Widget _sections()=>ListView(padding:const EdgeInsets.all(16),children:[
    Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('الأقسام والتارجت',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      TextButton.icon(onPressed:_editSections,icon:const Icon(Icons.edit),label:const Text('تعديل'))
    ]),
    ...targets.keys.map((k)=>_sectionTile(k)),
    const SizedBox(height:80),
  ]);

  Future<void> _settings() async {
    final target=TextEditingController(text:monthlyTarget.toStringAsFixed(0));
    final f=TextEditingController(text:firstPercent.toStringAsFixed(0));
    final s=TextEditingController(text:secondPercent.toStringAsFixed(0));
    await showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('إعداد التارجت الشهري'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      _field(target,'التارجت الشهري'),_field(f,'نسبة أول 15 يوم %'),_field(s,'نسبة باقي الشهر %'),
      const SizedBox(height:8),const Text('مجموع النسب لازم يساوي 100%')
    ]),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
      FilledButton(onPressed:(){
        final a=double.tryParse(target.text), b=double.tryParse(f.text), c=double.tryParse(s.text);
        if(a==null||b==null||c==null||a<0||b<0||c<0||(b+c-100).abs()>0.01){snack('راجع القيم: النسب لازم مجموعها 100%');return;}
        setState(()=>{monthlyTarget=a,firstPercent=b,secondPercent=c});_save();Navigator.pop(ctx);
      },child:const Text('حفظ'))
    ]));
  }
  Widget _field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label,border:const OutlineInputBorder())));
  Future<void> _editSections() async {
    final controllers=targets.map((k,v)=>MapEntry(k,TextEditingController(text:v.toStringAsFixed(0))));
    final name=TextEditingController();
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:const Text('تعديل الأقسام'),content:SizedBox(width:360,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        ...controllers.entries.map((e)=>Row(children:[Expanded(child:Text(e.key)),SizedBox(width:120,child:_field(e.value,'التارجت')),IconButton(onPressed:(){controllers.remove(e.key);refresh((){});},icon:const Icon(Icons.delete_outline))])),
        TextField(controller:name,decoration:const InputDecoration(labelText:'اسم قسم جديد')),
        TextButton.icon(onPressed:(){if(name.text.trim().isNotEmpty&&!controllers.containsKey(name.text.trim())){controllers[name.text.trim()]=TextEditingController(text:'0');name.clear();refresh((){});}},icon:const Icon(Icons.add),label:const Text('إضافة قسم'))
      ]))),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
        FilledButton(onPressed:(){
          final next=<String,double>{}; for(final e in controllers.entries){next[e.key]=double.tryParse(e.value.text)??0;}
          setState(()=>targets=next);_save();Navigator.pop(ctx);
        },child:const Text('حفظ'))
      ])));
  }

  Future<void> _addSale() async {
    final date=ValueNotifier<DateTime>(DateTime.now());
    final controllers=targets.keys.map((k)=>MapEntry(k,TextEditingController())).toList();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('إضافة إنتاجية يومية'),content:SizedBox(width:360,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ValueListenableBuilder(valueListenable:date,builder:(ctx,d,_)=>ListTile(contentPadding:EdgeInsets.zero,title:Text('التاريخ: ${d.day}/${d.month}/${d.year}'),trailing:const Icon(Icons.calendar_month),onTap:()async{final x=await showDatePicker(context:ctx,initialDate:d,firstDate:DateTime(2020),lastDate:DateTime(2100));if(x!=null)date.value=x;})),
      ...controllers.map((e)=>_field(e.value,e.key)),
    ]))),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
      FilledButton(onPressed:(){
        final values=<String,double>{};for(final e in controllers){final v=double.tryParse(e.value.text)??0;if(v>0)values[e.key]=v;}
        if(values.isEmpty){snack('أدخل إنتاجية قسم واحد على الأقل');return;}
        setState(()=>entries.add(SaleEntry(DateTime.now().microsecondsSinceEpoch.toString(),date.value,values)));
        _save();Navigator.pop(ctx);snack('تم حفظ الإنتاجية');
      },child:const Text('حفظ'))
    ]));
  }

  Widget _reports()=>ReportPage(entries:entries,targets:targets,monthlyTarget:monthlyTarget,money:money,onDelete:(id){setState(()=>entries.removeWhere((e)=>e.id==id));_save();});
}

class ReportPage extends StatefulWidget {
  final List<SaleEntry> entries; final Map<String,double> targets; final double monthlyTarget;
  final String Function(double) money; final ValueChanged<String> onDelete;
  const ReportPage({super.key,required this.entries,required this.targets,required this.monthlyTarget,required this.money,required this.onDelete});
  @override State<ReportPage> createState()=>_ReportPageState();
}
class _ReportPageState extends State<ReportPage>{
  DateTime from=DateTime(DateTime.now().year,DateTime.now().month,1),to=DateTime.now();
  @override Widget build(BuildContext context){
    final list=widget.entries.where((e)=>!e.date.isBefore(DateTime(from.year,from.month,from.day))&&!e.date.isAfter(DateTime(to.year,to.month,to.day,23,59,59))).toList()..sort((a,b)=>b.date.compareTo(a.date));
    double total=0;final bySection=<String,double>{for(final k in widget.targets.keys)k:0};
    for(final e in list){for(final v in e.values.entries){total+=v.value;bySection[v.key]=(bySection[v.key]??0)+v.value;}}
    Future<void> pick(bool start)async{final d=await showDatePicker(context:context,initialDate:start?from:to,firstDate:DateTime(2020),lastDate:DateTime(2100));if(d!=null)setState(()=>start?from=d:to=d);}
    return ListView(padding:const EdgeInsets.all(16),children:[
      const Text('تقارير الإنتاجية',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
        Row(children:[Expanded(child:TextButton.icon(onPressed:()=>pick(true),icon:const Icon(Icons.calendar_today),label:Text('من ${from.day}/${from.month}/${from.year}'))),Expanded(child:TextButton.icon(onPressed:()=>pick(false),icon:const Icon(Icons.event),label:Text('إلى ${to.day}/${to.month}/${to.year}')))]),
        const Divider(),Text('إجمالي الإنتاجية: ${widget.money(total)} ج.م',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        Text('عدد الأيام المسجلة: ${list.map((e)=>DateUtils.dateOnly(e.date)).toSet().length}')
      ]))),
      const SizedBox(height:8),const Text('تفصيل الأقسام',style:TextStyle(fontWeight:FontWeight.bold)),
      ...bySection.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text('التارجت الشهري: ${widget.money(widget.targets[e.key]??0)}'),trailing:Text(widget.money(e.value),style:const TextStyle(fontWeight:FontWeight.bold))))),
      const SizedBox(height:8),const Text('السجلات اليومية',style:TextStyle(fontWeight:FontWeight.bold)),
      if(list.isEmpty)const Padding(padding:EdgeInsets.all(20),child:Text('مفيش إنتاجية مسجلة في الفترة دي')),
      ...list.map((e)=>Card(child:ListTile(title:Text('${e.date.day}/${e.date.month}/${e.date.year}'),subtitle:Text(e.values.entries.map((x)=>'${x.key}: ${widget.money(x.value)}').join(' • ')),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>widget.onDelete(e.id)))))
    ]);
  }
}
