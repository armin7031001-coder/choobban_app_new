import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import 'dart:async';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  await NotificationService.initialize();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    NotificationService.showOrderNotification(
      title: message.notification?.title ?? 'سفارش جدید',
      body: message.notification?.body ?? '',
      orderId: message.data['orderId'],
    );
  });
  
  runApp(const ChoobbanApp());
}

class ChoobbanApp extends StatelessWidget {
  const ChoobbanApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'نصب پلاس',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
        fontFamily: 'Tahoma',
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const SplashScreen(),
    );
  }
}

// توابع کمکی ارتباطی
Future<void> openMap(String address, String city) async {
  final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent("$city، $address")}');
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) throw Exception('خطا در مسیریابی');
}

Future<void> makePhoneCall(String phoneNumber) async {
  final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
  if (!await launchUrl(launchUri)) throw Exception('نمی‌توان تماس گرفت');
}

Future<void> openWhatsApp(String phoneNumber) async {
  var phone = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (phone.startsWith('0')) phone = '98' + phone.substring(1);
  final url = Uri.parse('https://wa.me/$phone');
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) throw Exception('خطا در باز کردن واتس‌اپ');
}

Future<void> openEitaa(String phoneNumber) async {
  var phone = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (phone.startsWith('0')) phone = phone.substring(1);
  final url = Uri.parse('https://eitaa.com/$phone');
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
    throw Exception('خطا در باز کردن ایتا');
  }
}

Future<void> openSMS(String phoneNumber) async {
  final Uri launchUri = Uri(scheme: 'sms', path: phoneNumber);
  if (!await launchUrl(launchUri)) throw Exception('نمی‌توان پیامک ارسال کرد');
}

// ==========================================
// 0. صفحه شروع (Splash Screen)
// ==========================================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 3), () {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const LoginScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(seconds: 2),
              curve: Curves.easeOutBack,
              builder: (context, double value, child) => Transform.scale(scale: value, child: child),
              child: const Text('🪵', style: TextStyle(fontSize: 90)),
            ),
            const SizedBox(height: 20),
            const Text('نصب پلاس', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2)),
            const SizedBox(height: 10),
            const Text('سامانه هوشمند مدیریت نصب درب', style: TextStyle(fontSize: 14, color: Colors.white70)),
            const SizedBox(height: 50),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 1. صفحه لاگین
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    String input = _phoneController.text.trim();
    if (input.isEmpty) return;
    setState(() => _isLoading = true);

    try {
      if (input.toLowerCase() == 'admin') {
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const AdminDashboard()));
        return;
      }
      final inst = await FirebaseFirestore.instance.collection('installers').where('phone', isEqualTo: input).get();
      if (inst.docs.isNotEmpty) {
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => InstallerDashboard(installerId: inst.docs.first.id, installerName: inst.docs.first.data()['name'] ?? 'نصاب')));
        return;
      }
      final meas = await FirebaseFirestore.instance.collection('measurers').where('phone', isEqualTo: input).get();
      if (meas.docs.isNotEmpty) {
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => MeasurerDashboard(measurerId: meas.docs.first.id, measurerName: meas.docs.first.data()['name'] ?? 'اندازه‌گیر')));
        return;
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کاربر یافت نشد'), backgroundColor: Colors.red));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('🪵 نصب پلاس', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.teal)),
              const SizedBox(height: 10),
              const Text('برای ورود ادمین کلمه admin را وارد کنید', style: TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 20),
              TextField(controller: _phoneController, keyboardType: TextInputType.text, decoration: const InputDecoration(labelText: 'شماره موبایل / admin', border: OutlineInputBorder(), prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, minimumSize: const Size(double.infinity, 50)),
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('ورود به پنل', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 2. پنل ادمین (Admin)
// ==========================================
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;
  int _peopleTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پنل مدیریت ادمین'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const LoginScreen())))],
      ),
      floatingActionButton: _selectedIndex == 1
          ? FloatingActionButton(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (c) => AddPersonModal(isInstaller: _peopleTabIndex == 0),
                );
              },
              backgroundColor: Colors.teal,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const AdminOrdersTab(),
          DefaultTabController(
            length: 2,
            child: Column(
              children: [
                TabBar(
                  labelColor: Colors.teal,
                  indicatorColor: Colors.teal,
                  onTap: (index) => setState(() => _peopleTabIndex = index),
                  tabs: const [Tab(text: 'نصاب‌ها', icon: Icon(Icons.engineering)), Tab(text: 'اندازه‌گیرها', icon: Icon(Icons.straighten))],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildPeopleList(context, 'installers', 'نصابی ثبت نشده است.'),
                      _buildPeopleList(context, 'measurers', 'اندازه‌گیری ثبت نشده است.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const AdminSettingsTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.teal,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'سفارش‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'افراد'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'تنظیمات'),
        ],
      ),
    );
  }

  Widget _buildPeopleList(BuildContext context, String collectionName, String emptyText) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection(collectionName).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snap.hasData || snap.data!.docs.isEmpty) return Center(child: Text(emptyText));
        
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: snap.data!.docs.length,
          itemBuilder: (context, i) {
            final doc = snap.data!.docs[i];
            final data = doc.data() as Map<String, dynamic>;
            return Card(
              elevation: 2, margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: collectionName == 'installers' ? Colors.teal.shade100 : Colors.purple.shade100, child: Icon(collectionName == 'installers' ? Icons.engineering : Icons.straighten, color: collectionName == 'installers' ? Colors.teal : Colors.purple)),
                title: Text(data['name'] ?? 'نامشخص', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('شماره: ${data['phone']} | شهر: ${data['city']}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => makePhoneCall(data['phone'])),
                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deletePerson(context, collectionName, doc.id, data['name'] ?? '')),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _deletePerson(BuildContext context, String collection, String id, String name) async {
    bool? confirm = await showDialog(context: context, builder: (c) => AlertDialog(title: const Text('حذف کاربر'), content: Text('آیا از حذف "$name" مطمئن هستید؟'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')), ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: Colors.white)))]));
    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection(collection).doc(id).delete();
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🗑 کاربر حذف شد'), backgroundColor: Colors.red));
      } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red)); }
    }
  }
}

class AddPersonModal extends StatefulWidget {
  final bool isInstaller;
  const AddPersonModal({super.key, required this.isInstaller});
  @override
  State<AddPersonModal> createState() => _AddPersonModalState();
}

class _AddPersonModalState extends State<AddPersonModal> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  bool _isLoading = false;

  Future<void> _save() async {
    if (_nameController.text.isEmpty || _phoneController.text.isEmpty || _cityController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection(widget.isInstaller ? 'installers' : 'measurers').add({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'city': _cityController.text.trim(),
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ کاربر جدید اضافه شد'), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red));
    } finally { if (mounted) setState(() => _isLoading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 20, right: 20, top: 20),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('افزودن ${widget.isInstaller ? "نصاب" : "اندازه‌گیر"} جدید', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.teal)),
            const SizedBox(height: 20),
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره موبایل', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _cityController, decoration: const InputDecoration(labelText: 'شهر', border: OutlineInputBorder())),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _save,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, minimumSize: const Size(double.infinity, 50)),
              child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('ذخیره', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class AdminOrdersTab extends StatelessWidget {
  const AdminOrdersTab({super.key});

  void _showAssignBottomSheet(BuildContext context, String orderId, Map<String, dynamic> orderData) {
    String? selectedInstallerId = orderData['installerId'];
    String? selectedMeasurerId = orderData['measurerId'];

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 20, right: 20, top: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('👤 تخصیص سفارش', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.teal)),
                    const SizedBox(height: 20),
                    FutureBuilder<QuerySnapshot>(
                      future: FirebaseFirestore.instance.collection('installers').get(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const LinearProgressIndicator();
                        return DropdownButtonFormField<String>(
                          decoration: const InputDecoration(labelText: 'انتخاب نصاب', border: OutlineInputBorder()),
                          value: selectedInstallerId,
                          items: [const DropdownMenuItem(value: null, child: Text('بدون نصاب')), ...snapshot.data!.docs.map((doc) => DropdownMenuItem(value: doc.id, child: Text(doc['name'] ?? 'ناشناس')))],
                          onChanged: (val) => setModalState(() { selectedInstallerId = val; }),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    FutureBuilder<QuerySnapshot>(
                      future: FirebaseFirestore.instance.collection('measurers').get(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) return const LinearProgressIndicator();
                        return DropdownButtonFormField<String>(
                          decoration: const InputDecoration(labelText: 'انتخاب اندازه‌گیر', border: OutlineInputBorder()),
                          value: selectedMeasurerId,
                          items: [const DropdownMenuItem(value: null, child: Text('بدون اندازه‌گیر')), ...snapshot.data!.docs.map((doc) => DropdownMenuItem(value: doc.id, child: Text(doc['name'] ?? 'ناشناس')))],
                          onChanged: (val) => setModalState(() { selectedMeasurerId = val; }),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () async {
                        String newStatus = orderData['status'];
                        if (selectedInstallerId != null && newStatus != 'installing' && newStatus != 'done') { newStatus = 'assigned'; }
                        else if (selectedMeasurerId != null && (newStatus == 'pending' || newStatus == 'site_pending')) { newStatus = 'measure_assigned'; }
                        else if (selectedInstallerId == null && selectedMeasurerId == null) { newStatus = 'site_pending'; }

                        await FirebaseFirestore.instance.collection('orders').doc(orderId).update({'installerId': selectedInstallerId, 'measurerId': selectedMeasurerId, 'status': newStatus});
                        if (context.mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تخصیص انجام شد'), backgroundColor: Colors.green)); }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, minimumSize: const Size(double.infinity, 50)),
                      child: const Text('💾 ذخیره تخصیص', style: TextStyle(color: Colors.white)),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snap.hasData || snap.data!.docs.isEmpty) return const Center(child: Text('هیچ سفارشی ثبت نشده است.'));
        
        return ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: snap.data!.docs.length,
          itemBuilder: (context, i) {
            final doc = snap.data!.docs[i]; final data = doc.data() as Map<String, dynamic>;
            String status = data['status'] ?? 'pending';
            Color statusColor = Colors.grey; String statusText = 'نامشخص';
            if (status == 'pending') { statusColor = Colors.purple; statusText = 'استخر اسنپ'; } else if (status == 'site_pending') { statusColor = Colors.blueGrey; statusText = 'در انتظار سایت'; } else if (status == 'assigned') { statusColor = Colors.blue; statusText = 'تخصیص نصاب'; } else if (status == 'installing') { statusColor = Colors.orange; statusText = 'در حال نصب'; } else if (status == 'done') { statusColor = Colors.green; statusText = 'تکمیل شده'; } else if (status == 'measured') { statusColor = Colors.cyan; statusText = 'اندازه‌گیری شده'; } else if (status == 'measure_assigned') { statusColor = Colors.indigo; statusText = 'اعزام اندازه‌گیر'; } else if (status == 'cancelled') { statusColor = Colors.red; statusText = 'لغو شده'; }

            return Card(
              elevation: 3, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('کد: ${doc.id.substring(doc.id.length - 6)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Text(statusText, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold)))]),
                    const Divider(),
                    Text('مشتری: ${data['carpenter']} (${data['phone']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('شهر: ${data['city']}'),
                    Text('نوع درب: ${data['door']} - تعداد: ${data['qty']}'),
                    if (data['installerId'] != null || data['measurerId'] != null) ...[
                      const SizedBox(height: 8),
                      if (data['installerId'] != null) Text('نصاب: ${data['installerName'] ?? 'ثبت شده'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue)),
                      if (data['measurerId'] != null) Text('اندازه‌گیر: ${data['measurerName'] ?? 'ثبت شده'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo)),
                    ],
                    const SizedBox(height: 8),
                    
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => makePhoneCall(data['phone'])),
                        IconButton(icon: const Icon(Icons.message, color: Colors.blue), onPressed: () => openSMS(data['phone'])),
                        IconButton(icon: const Icon(Icons.wechat, color: Colors.green), onPressed: () => openWhatsApp(data['phone'])), 
                        IconButton(icon: const Icon(Icons.chat_bubble, color: Colors.orange), onPressed: () => openEitaa(data['phone'])),
                        TextButton.icon(icon: const Icon(Icons.person_add, color: Colors.purple, size: 18), label: const Text('تخصیص', style: TextStyle(color: Colors.purple)), onPressed: () => _showAssignBottomSheet(context, doc.id, data)),
                        TextButton.icon(icon: const Icon(Icons.edit, color: Colors.blue, size: 18), label: const Text('ویرایش', style: TextStyle(color: Colors.blue)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => AdminEditOrderScreen(orderId: doc.id, orderData: data)))),
                      ],
                    )
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class AdminEditOrderScreen extends StatefulWidget {
  final String orderId;
  final Map<String, dynamic> orderData;
  const AdminEditOrderScreen({super.key, required this.orderId, required this.orderData});
  @override
  State<AdminEditOrderScreen> createState() => _AdminEditOrderScreenState();
}

class _AdminEditOrderScreenState extends State<AdminEditOrderScreen> {
  final _carpenterController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  final _addressController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isLoading = false;
  List<Map<String, dynamic>> _doors = [];

  @override
  void initState() {
    super.initState();
    _carpenterController.text = widget.orderData['carpenter'] ?? '';
    _phoneController.text = widget.orderData['phone'] ?? '';
    _cityController.text = widget.orderData['city'] ?? '';
    _addressController.text = widget.orderData['address'] ?? '';
    _notesController.text = widget.orderData['notes'] ?? '';
    if (widget.orderData['doorDetails'] != null) {
      for (var detail in widget.orderData['doorDetails']) {
        _doors.add({'typeController': TextEditingController(text: detail['type'] ?? ''), 'qty': detail['qty'] ?? 1});
      }
    }
  }

  void _addDoorRow() { setState(() { _doors.add({'typeController': TextEditingController(text: ''), 'qty': 1}); }); }
  void _removeDoorRow(int index) { setState(() { _doors.removeAt(index); }); }

  Future<void> _submitEdit() async {
    setState(() => _isLoading = true);
    try {
      int totalQty = 0; List<String> summaryList = []; List<Map<String, dynamic>> finalDoorDetails = [];
      for (var door in _doors) {
        String type = door['typeController'].text.trim();
        if (type.isEmpty) type = 'درب (بدون نام)';
        int q = int.tryParse(door['qty'].toString()) ?? 1;
        totalQty += q; summaryList.add('$type ($q)');
        finalDoorDetails.add({'type': type, 'qty': q});
      }
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({'carpenter': _carpenterController.text.trim(), 'phone': _phoneController.text.trim(), 'city': _cityController.text.trim(), 'address': _addressController.text.trim(), 'notes': _notesController.text.trim(), 'door': summaryList.join(' + '), 'qty': totalQty, 'doorDetails': finalDoorDetails});
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ ویرایش شد'), backgroundColor: Colors.green)); Navigator.pop(context); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red)); } finally { if (mounted) setState(() => _isLoading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ویرایش سفارش'), backgroundColor: Colors.blue, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _carpenterController, decoration: const InputDecoration(labelText: 'نام مشتری', border: OutlineInputBorder())), const SizedBox(height: 12),
            TextField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس', border: OutlineInputBorder())), const SizedBox(height: 12),
            TextField(controller: _cityController, decoration: const InputDecoration(labelText: 'شهر', border: OutlineInputBorder())), const SizedBox(height: 12),
            TextField(controller: _addressController, maxLines: 2, decoration: const InputDecoration(labelText: 'آدرس دقیق', border: OutlineInputBorder())), const SizedBox(height: 12),
            TextField(controller: _notesController, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات', border: OutlineInputBorder())), const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('اقلام سفارش', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)), TextButton.icon(onPressed: _addDoorRow, icon: const Icon(Icons.add, color: Colors.teal), label: const Text('افزودن'))]), const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _doors.length,
              itemBuilder: (context, index) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: TextField(controller: _doors[index]['typeController'], decoration: const InputDecoration(hintText: 'نام درب', border: InputBorder.none, isDense: true))),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          InkWell(onTap: () { setState(() { int current = int.tryParse(_doors[index]['qty'].toString()) ?? 1; if (current > 1) _doors[index]['qty'] = current - 1; }); }, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Icon(Icons.remove, size: 18, color: Colors.red))),
                          Text('${_doors[index]['qty']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          InkWell(onTap: () { setState(() { int current = int.tryParse(_doors[index]['qty'].toString()) ?? 1; _doors[index]['qty'] = current + 1; }); }, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Icon(Icons.add, size: 18, color: Colors.green))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 20), onPressed: () => _removeDoorRow(index), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 30),
            ElevatedButton(onPressed: _isLoading ? null : _submitEdit, style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, minimumSize: const Size(double.infinity, 50)), child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('ذخیره تغییرات', style: TextStyle(color: Colors.white))),
          ],
        ),
      ),
    );
  }
}

class AdminSettingsTab extends StatelessWidget {
  const AdminSettingsTab({super.key});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircleAvatar(radius: 50, backgroundColor: Colors.teal, child: Icon(Icons.admin_panel_settings, size: 50, color: Colors.white)),
          const SizedBox(height: 20),
          const Text('مدیر سیستم', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 40),
          ElevatedButton.icon(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const LoginScreen())), icon: const Icon(Icons.logout, color: Colors.white), label: const Text('خروج از حساب', style: TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(200, 50))),
        ],
      ),
    );
  }
}

// ==========================================
// 3. پنل نصاب (Installer)
// ==========================================
class InstallerDashboard extends StatefulWidget {
  final String installerId;
  final String installerName;
  const InstallerDashboard({super.key, required this.installerId, required this.installerName});
  @override
  State<InstallerDashboard> createState() => _InstallerDashboardState();
}

class _InstallerDashboardState extends State<InstallerDashboard> {
  int _selectedIndex = 0;
  int _lastPendingCount = 0; 
  bool _hasNewOrder = false; 
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription? _ordersSubscription;

  late List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _registerFcmToken();
    _pages = [
      InstallerHomeTab(installerName: widget.installerName, installerId: widget.installerId, onTabChange: (index) => setState(() => _selectedIndex = index)),
      InstallerSnapTab(installerId: widget.installerId, installerName: widget.installerName, onSeen: () => setState(() => _hasNewOrder = false)),
      InstallerActiveOrdersTab(installerId: widget.installerId),
      InstallerHistoryTab(installerId: widget.installerId),
      InstallerProfileTab(installerId: widget.installerId),
    ];

    _ordersSubscription = FirebaseFirestore.instance.collection('orders').where('status', isEqualTo: 'pending').snapshots().listen((snapshot) {
      int currentPending = snapshot.docs.length;
      
      if (currentPending > _lastPendingCount) {
        setState(() { _hasNewOrder = true; });
        _playNotificationSound();
      }
      _lastPendingCount = currentPending;
    });
  }

  Future<void> _registerFcmToken() async {
    final token = await NotificationService.getFcmToken();
    if (token != null) {
      await FirebaseFirestore.instance
          .collection('installers')
          .doc(widget.installerId)
          .update({
        'fcmToken': token,
        'fcmUpdatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  void _playNotificationSound() async {
    try {
      await _audioPlayer.play(AssetSource('assets/beep.wav'));
    } catch (e) { 
      print("Error playing sound: $e"); 
    }
  }

  @override
  void dispose() {
    _ordersSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('نصاب: ${widget.installerName}'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex, 
        onTap: (index) {
          setState(() => _selectedIndex = index);
          if (index == 1) setState(() => _hasNewOrder = false); 
        }, 
        selectedItemColor: Colors.teal,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'داشبورد'),
          BottomNavigationBarItem(
            icon: Stack(
              children: [
                const Icon(Icons.bolt),
                if (_hasNewOrder)
                  Positioned(right: 0, top: 0, child: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: const Text('!', style: TextStyle(color: Colors.white, fontSize: 10)))),
              ],
            ),
            label: 'استخر اسنپ',
          ),
          const BottomNavigationBarItem(icon: Icon(Icons.assignment), label: 'کارهای جاری'),
          const BottomNavigationBarItem(icon: Icon(Icons.history), label: 'تاریخچه'),
          const BottomNavigationBarItem(icon: Icon(Icons.person), label: 'پروفایل'),
        ],
      ),
    );
  }
}

class InstallerHomeTab extends StatelessWidget {
  final String installerName;
  final String installerId;
  final Function(int) onTabChange;
  const InstallerHomeTab({super.key, required this.installerName, required this.installerId, required this.onTabChange});

  Widget _buildAnimatedStatCard(int index, String title, String count, Color color, IconData icon, VoidCallback onTap) {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1), duration: Duration(milliseconds: 400 + (index * 150)), curve: Curves.easeOut,
      builder: (context, double value, child) => Transform.translate(offset: Offset(0, 20 * (1 - value)), child: Opacity(opacity: value, child: child)),
      child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: color, size: 30), const SizedBox(height: 8), Text(count, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)), Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey))]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        int pending = 0, assigned = 0, installing = 0, done = 0;
        
        for (var doc in snapshot.data!.docs) {
          var data = doc.data() as Map<String, dynamic>;
          
          if (data['status'] == 'pending') {
            List rejectedBy = data['rejectedBy'] ?? [];
            if (!rejectedBy.contains(installerId)) {
              pending++;
            }
          }
          
          if (data['installerId'] == installerId) {
            if (data['status'] == 'assigned') assigned++;
            if (data['status'] == 'installing') installing++;
            if (data['status'] == 'done') done++;
          }
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('خوش آمدید 👋', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Text(installerName, style: const TextStyle(fontSize: 16, color: Colors.grey)),
              const SizedBox(height: 24),
              const Text('📊 خلاصه وضعیت شما', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.5,
                children: [
                  _buildAnimatedStatCard(0, 'استخر اسنپ', pending.toString(), Colors.purple, Icons.bolt, () => onTabChange(1)),
                  _buildAnimatedStatCard(1, 'منتظر نصب', assigned.toString(), Colors.blue, Icons.timer, () => onTabChange(2)),
                  _buildAnimatedStatCard(2, 'در حال نصب', installing.toString(), Colors.orange, Icons.handyman, () => onTabChange(2)),
                  _buildAnimatedStatCard(3, 'تکمیل شده', done.toString(), Colors.green, Icons.check_circle, () => onTabChange(3)),
                ],
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(onPressed: () => onTabChange(1), icon: const Icon(Icons.search, color: Colors.white), label: const Text('مشاهده سفارش‌های آزاد (اسنپ)', style: TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, minimumSize: const Size(double.infinity, 50))),
              const SizedBox(height: 10),
              ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => InstallerReportScreen(installerId: installerId))), icon: const Icon(Icons.bar_chart, color: Colors.white), label: const Text('مشاهده گزارش کارکرد', style: TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, minimumSize: const Size(double.infinity, 50))),
            ],
          ),
        );
      },
    );
  }
}

class InstallerSnapTab extends StatelessWidget {
  final String installerId;
  final String installerName;
  final VoidCallback onSeen;
  const InstallerSnapTab({super.key, required this.installerId, required this.installerName, required this.onSeen});

  Future<void> _acceptOrder(BuildContext context, String orderId) async {
    try {
      final ref = FirebaseFirestore.instance.collection('orders').doc(orderId);
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(ref);
        if (snap['status'] == 'pending') {
          transaction.update(ref, {'status': 'assigned', 'installerId': installerId, 'installerName': installerName});
        } else {
          throw Exception('این سفارش هم‌اکنون توسط نصاب دیگری پذیرفته شد.');
        }
      });
      if (context.mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ سفارش پذیرفته شد!'), backgroundColor: Colors.green)); }
    } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ ${e.toString().replaceAll("Exception: ", "")}'), backgroundColor: Colors.red)); }
  }

  Future<void> _rejectOrder(BuildContext context, String orderId, {bool closeBottomSheet = false}) async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).update({
        'rejectedBy': FieldValue.arrayUnion([installerId])
      });
      if (context.mounted) {
        if (closeBottomSheet) {
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('❌ سفارش برای شما رد شد.'), backgroundColor: Colors.orange));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red));
    }
  }

  void _showOrderDetails(BuildContext context, String orderId, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('📋 جزئیات سفارش', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.teal)), IconButton(icon: const Icon(Icons.close, color: Colors.red, size: 28), onPressed: () => Navigator.pop(context))]),
                const Divider(height: 20),
                ListTile(leading: const Icon(Icons.person), title: Text('مشتری: ${data['carpenter']}')),
                ListTile(leading: const Icon(Icons.location_city), title: Text('شهر: ${data['city']}')),
                ListTile(leading: const Icon(Icons.home), title: Text('آدرس: ${data['address']}')),
                ListTile(leading: const Icon(Icons.door_front_door), title: Text('نوع درب: ${data['door']} (${data['qty']} عدد)')),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(icon: const Icon(Icons.call, color: Colors.green, size: 30), onPressed: () => makePhoneCall(data['phone'])),
                    IconButton(icon: const Icon(Icons.message, color: Colors.blue, size: 30), onPressed: () => openSMS(data['phone'])),
                    IconButton(icon: const Icon(Icons.wechat, color: Colors.green, size: 30), onPressed: () => openWhatsApp(data['phone'])),
                    IconButton(icon: const Icon(Icons.chat_bubble, color: Colors.orange, size: 30), onPressed: () => openEitaa(data['phone'])),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () => openMap(data['address'] ?? '', data['city'] ?? ''), icon: const Icon(Icons.map, color: Colors.teal), label: const Text('مسیریابی', style: TextStyle(color: Colors.teal)), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), side: const BorderSide(color: Colors.teal)))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _rejectOrder(context, orderId, closeBottomSheet: true),
                        icon: const Icon(Icons.close, color: Colors.red),
                        label: const Text('رد', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), side: const BorderSide(color: Colors.red)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: ElevatedButton.icon(onPressed: () => _acceptOrder(context, orderId), icon: const Icon(Icons.check_circle, color: Colors.white), label: const Text('قبول سفارش', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, minimumSize: const Size(0, 50)))),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => onSeen());

    return Column(
      children: [
        Container(width: double.infinity, padding: const EdgeInsets.all(12), color: Colors.purple.shade50, child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.bolt, color: Colors.purple), SizedBox(width: 5), Text('استخر زنده سفارشات', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple, fontSize: 13))])),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('orders').where('status', isEqualTo: 'pending').snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snap.hasData || snap.data!.docs.isEmpty) return const Center(child: Text('هیچ سفارش آزادی در حال حاضر وجود ندارد.'));
              
              var availableOrders = snap.data!.docs.where((doc) {
                var data = doc.data() as Map<String, dynamic>;
                List rejectedBy = data['rejectedBy'] ?? [];
                return !rejectedBy.contains(installerId); 
              }).toList();

              if (availableOrders.isEmpty) return const Center(child: Text('سفارش جدیدی برای شما موجود نیست.'));

              return RefreshIndicator(
                onRefresh: () async { await Future.delayed(const Duration(seconds: 1)); },
                child: ListView.builder(
                  padding: const EdgeInsets.all(12), itemCount: availableOrders.length,
                  itemBuilder: (context, i) {
                    final doc = availableOrders[i]; final data = doc.data() as Map<String, dynamic>;
                    return Card(
                      elevation: 4, margin: const EdgeInsets.only(bottom: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16), onTap: () => _showOrderDetails(context, doc.id, data),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Text('سفارش جدید', style: TextStyle(color: Colors.purple, fontSize: 12, fontWeight: FontWeight.bold))), Text('کد: ${doc.id.substring(doc.id.length - 6)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))]),
                              const SizedBox(height: 12),
                              Text('${data['carpenter']} - ${data['city']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                              const SizedBox(height: 8),
                              Row(children: [const Icon(Icons.location_on, color: Colors.grey, size: 16), const SizedBox(width: 4), Expanded(child: Text(data['address'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey, fontSize: 13)))]),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 45,
                                    child: IconButton(
                                      icon: const Icon(Icons.close, color: Colors.red),
                                      onPressed: () => _rejectOrder(context, doc.id),
                                      tooltip: 'رد کردن',
                                    ),
                                  ),
                                  Expanded(child: OutlinedButton(onPressed: () => _showOrderDetails(context, doc.id, data), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.teal), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: const Text('جزئیات', style: TextStyle(color: Colors.teal)))),
                                  const SizedBox(width: 10),
                                  Expanded(flex: 2, child: ElevatedButton(onPressed: () => _acceptOrder(context, doc.id), style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: const Text('قبول سفارش', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))))
                                ],
                              )
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class InstallerActiveOrdersTab extends StatelessWidget {
  final String installerId;
  const InstallerActiveOrdersTab({super.key, required this.installerId});

  Future<void> _updateStatus(BuildContext context, String orderId, String status) async {
    try { await FirebaseFirestore.instance.collection('orders').doc(orderId).update({'status': status}); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'installing' ? 'شروع شد' : 'تکمیل شد'), backgroundColor: Colors.green)); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red)); }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').where('installerId', isEqualTo: installerId).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snap.hasData) return const SizedBox();
        var activeOrders = snap.data!.docs.where((doc) { var st = (doc.data() as Map<String, dynamic>)['status']; return st == 'assigned' || st == 'installing'; }).toList();
        if (activeOrders.isEmpty) return const Center(child: Text('شما سفارش جاری ندارید.'));
        
        return ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: activeOrders.length,
          itemBuilder: (context, i) {
            final doc = activeOrders[i]; final data = doc.data() as Map<String, dynamic>;
            String st = data['status']; Color badgeColor = st == 'installing' ? Colors.orange : Colors.blue;
            String badgeText = st == 'installing' ? 'در حال نصب' : 'تخصیص یافته';
            bool hasMeasurements = data['measurements'] != null && (data['measurements'] as List).isNotEmpty;

            return Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('مشتری: ${data['carpenter']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: badgeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Text(badgeText, style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.bold)))]),
                    const Divider(),
                    Text('آدرس: ${data['address']}'),
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => makePhoneCall(data['phone'])),
                      IconButton(icon: const Icon(Icons.message, color: Colors.blue), onPressed: () => openSMS(data['phone'])),
                      IconButton(icon: const Icon(Icons.wechat, color: Colors.green), onPressed: () => openWhatsApp(data['phone'])),
                      IconButton(icon: const Icon(Icons.chat_bubble, color: Colors.orange), onPressed: () => openEitaa(data['phone'])),
                    ]),
                    const SizedBox(height: 8),
                    if (hasMeasurements) SizedBox(width: double.infinity, child: OutlinedButton.icon(icon: const Icon(Icons.straighten, color: Colors.blue), label: const Text('مشاهده ابعاد ثبت‌شده', style: TextStyle(color: Colors.blue)), onPressed: () => _showMeasurementsDialog(context, List<Map<String, dynamic>>.from(data['measurements'])), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.blue)))),
                    if (hasMeasurements) const SizedBox(height: 8),
                    Row(children: [Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.directions, color: Colors.teal), label: const Text('مسیریابی', style: TextStyle(color: Colors.teal)), onPressed: () => openMap(data['address'], data['city']), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.teal)))), const SizedBox(width: 8), Expanded(child: ElevatedButton(onPressed: () => _updateStatus(context, doc.id, st == 'assigned' ? 'installing' : 'done'), style: ElevatedButton.styleFrom(backgroundColor: st == 'assigned' ? Colors.orange : Colors.green), child: Text(st == 'assigned' ? 'شروع نصب' : 'اتمام نصب', style: const TextStyle(color: Colors.white))))]),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showMeasurementsDialog(BuildContext context, List<Map<String, dynamic>> measurements) {
    showDialog(context: context, builder: (context) { return AlertDialog(title: const Text('📏 ابعاد ثبت شده'), content: SizedBox(width: double.maxFinite, child: ListView.builder(shrinkWrap: true, itemCount: measurements.length, itemBuilder: (context, index) { final m = measurements[index]; return ListTile(title: Text('درب ${index + 1} - ${m['type']}'), subtitle: Text('ارتفاع: ${m['height']} × عرض: ${m['width']} — بازشو: ${m['direction']}')); })), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))]); });
  }
}

class InstallerHistoryTab extends StatelessWidget {
  final String installerId;
  const InstallerHistoryTab({super.key, required this.installerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').where('installerId', isEqualTo: installerId).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snap.hasData) return const SizedBox();
        var historyOrders = snap.data!.docs.where((doc) { var st = (doc.data() as Map<String, dynamic>)['status']; return st == 'done' || st == 'cancelled'; }).toList();
        if (historyOrders.isEmpty) return const Center(child: Text('تاریخچه‌ای وجود ندارد.'));
        
        return ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: historyOrders.length,
          itemBuilder: (context, i) {
            final doc = historyOrders[i]; final data = doc.data() as Map<String, dynamic>;
            String st = data['status']; Color badgeColor = st == 'done' ? Colors.green : Colors.red;
            String badgeText = st == 'done' ? 'تکمیل شده' : 'لغو شده';

            return Card(
              elevation: 1,
              child: ListTile(title: Text('مشتری: ${data['carpenter']}', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('نوع درب: ${data['door']}'), trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: badgeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Text(badgeText, style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.bold)))),
            );
          },
        );
      },
    );
  }
}

class InstallerProfileTab extends StatelessWidget {
  final String installerId;
  const InstallerProfileTab({super.key, required this.installerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('installers').doc(installerId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        var data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) return const Center(child: Text('اطلاعات یافت نشد'));

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const CircleAvatar(radius: 50, backgroundColor: Colors.teal, child: Icon(Icons.engineering, size: 50, color: Colors.white)),
              const SizedBox(height: 16),
              Text(data['name'] ?? 'بدون نام', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('نصاب متخصص', style: TextStyle(color: Colors.grey, fontSize: 14)),
              const SizedBox(height: 30),
              Card(
                child: Column(
                  children: [
                    ListTile(leading: const Icon(Icons.phone, color: Colors.teal), title: const Text('شماره تماس'), subtitle: Text(data['phone'] ?? 'ثبت نشده')),
                    const Divider(height: 1),
                    ListTile(leading: const Icon(Icons.location_city, color: Colors.teal), title: const Text('شهر فعالیت'), subtitle: Text(data['city'] ?? 'ثبت نشده')),
                    const Divider(height: 1),
                    ListTile(leading: const Icon(Icons.home, color: Colors.teal), title: const Text('آدرس'), subtitle: Text(data['address'] ?? 'ثبت نشده')),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () { Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const LoginScreen())); }, icon: const Icon(Icons.logout, color: Colors.white), label: const Text('خروج از حساب کاربری', style: TextStyle(fontSize: 16, color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(0, 50)))),
            ],
          ),
        );
      },
    );
  }
}

class InstallerReportScreen extends StatelessWidget {
  final String installerId;
  const InstallerReportScreen({super.key, required this.installerId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('گزارش کارکرد من'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('orders').where('installerId', isEqualTo: installerId).where('status', isEqualTo: 'done').snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          var doneOrders = snap.data?.docs ?? [];
          int totalDone = doneOrders.length;

          return Column(
            children: [
              Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: const BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20))), child: Column(children: [const Text('تعداد کل نصب‌های موفق', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(height: 8), Text('$totalDone', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)), const Icon(Icons.check_circle, color: Colors.white, size: 30)])),
              const Padding(padding: EdgeInsets.all(16.0), child: Text('لیست پروژه‌های تکمیل‌شده', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal))),
              Expanded(
                child: doneOrders.isEmpty ? const Center(child: Text('هنوز هیچ پروژه‌ای را تکمیل نکرده‌اید.')) : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12), itemCount: doneOrders.length,
                  itemBuilder: (context, i) {
                    var data = doneOrders[i].data() as Map<String, dynamic>;
                    return Card(elevation: 1, margin: const EdgeInsets.only(bottom: 8), child: ListTile(leading: const CircleAvatar(backgroundColor: Colors.green, child: Icon(Icons.done, color: Colors.white)), title: Text(data['carpenter'] ?? 'مشتری', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${data['city']} - ${data['door']}'), trailing: const Icon(Icons.check, color: Colors.green)));
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ==========================================
// 4. پنل اندازه‌گیر (Measurer)
// ==========================================
class MeasurerDashboard extends StatefulWidget {
  final String measurerId;
  final String measurerName;
  const MeasurerDashboard({super.key, required this.measurerId, required this.measurerName});

  @override
  State<MeasurerDashboard> createState() => _MeasurerDashboardState();
}

class _MeasurerDashboardState extends State<MeasurerDashboard> {
  int _selectedIndex = 0;
  late List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      MeasurerHomeTab(measurerName: widget.measurerName, measurerId: widget.measurerId, onTabChange: (index) => setState(() => _selectedIndex = index)),
      MeasurerOrdersTab(measurerId: widget.measurerId, onlyActive: true),
      MeasurerOrdersTab(measurerId: widget.measurerId, onlyActive: false),
      MeasurerProfileTab(measurerId: widget.measurerId),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('اندازه‌گیر: ${widget.measurerName}'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex, onTap: (index) => setState(() => _selectedIndex = index), selectedItemColor: Colors.teal,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'داشبورد'),
          BottomNavigationBarItem(icon: Icon(Icons.straighten), label: 'کارهای جاری'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'تاریخچه'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'پروفایل'),
        ],
      ),
    );
  }
}

class MeasurerHomeTab extends StatelessWidget {
  final String measurerName;
  final String measurerId;
  final Function(int) onTabChange;
  const MeasurerHomeTab({super.key, required this.measurerName, required this.measurerId, required this.onTabChange});

  Widget _buildAnimatedStatCard(int index, String title, String count, Color color, IconData icon, VoidCallback onTap) {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1), duration: Duration(milliseconds: 400 + (index * 150)), curve: Curves.easeOut,
      builder: (context, double value, child) => Transform.translate(offset: Offset(0, 20 * (1 - value)), child: Opacity(opacity: value, child: child)),
      child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: color, size: 30), const SizedBox(height: 8), Text(count, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)), Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey))]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').where('measurerId', isEqualTo: measurerId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        int pending = 0, measured = 0;
        for (var doc in snapshot.data!.docs) {
          var data = doc.data() as Map<String, dynamic>;
          if (data['status'] == 'measure_assigned' || data['status'] == 'pending') pending++;
          if (data['status'] == 'measured' || data['status'] == 'assigned' || data['status'] == 'installing' || data['status'] == 'done') measured++;
        }
        
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('خوش آمدید 👋', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Text(measurerName, style: const TextStyle(fontSize: 16, color: Colors.grey)),
              const SizedBox(height: 24),
              const Text('📊 خلاصه وضعیت شما', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.5,
                children: [
                  _buildAnimatedStatCard(0, 'منتظر اندازه‌گیری', pending.toString(), Colors.orange, Icons.timer, () => onTabChange(1)),
                  _buildAnimatedStatCard(1, 'ثبت شده', measured.toString(), Colors.green, Icons.check_circle, () => onTabChange(2)),
                ],
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => MeasurerReportScreen(measurerId: measurerId))), icon: const Icon(Icons.bar_chart, color: Colors.white), label: const Text('مشاهده گزارش کارکرد', style: TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, minimumSize: const Size(double.infinity, 50))),
            ],
          ),
        );
      },
    );
  }
}

class MeasurerOrdersTab extends StatelessWidget {
  final String measurerId;
  final bool onlyActive;
  const MeasurerOrdersTab({super.key, required this.measurerId, required this.onlyActive});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').where('measurerId', isEqualTo: measurerId).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snap.hasData) return const SizedBox();
        var orders = snap.data!.docs.where((doc) { var st = (doc.data() as Map<String, dynamic>)['status'] ?? 'measure_assigned'; if (onlyActive) return st == 'measure_assigned' || st == 'pending' || st == 'measured'; else return st == 'assigned' || st == 'installing' || st == 'done' || st == 'cancelled'; }).toList();
        if (orders.isEmpty) return Center(child: Text(onlyActive ? 'شما کار جاری ندارید.' : 'تاریخچه‌ای وجود ندارد.'));
        
        return ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: orders.length,
          itemBuilder: (context, i) {
            final doc = orders[i]; final data = doc.data() as Map<String, dynamic>;
            String status = data['status'] ?? 'measure_assigned';
            bool isMeasured = (data['measurements'] != null && (data['measurements'] as List).isNotEmpty) || status == 'measured' || status == 'assigned' || status == 'installing' || status == 'done';

            return Card(
              elevation: 3, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('کد: ${doc.id.substring(doc.id.length - 6)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                    const Divider(),
                    Text('مشتری: ${data['carpenter']} (${data['city']})'),
                    Text('آدرس: ${data['address']}'),
                    if (onlyActive) ...[
                      const SizedBox(height: 10),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => makePhoneCall(data['phone'])),
                        IconButton(icon: const Icon(Icons.message, color: Colors.blue), onPressed: () => openSMS(data['phone'])),
                        IconButton(icon: const Icon(Icons.wechat, color: Colors.green), onPressed: () => openWhatsApp(data['phone'])),
                        IconButton(icon: const Icon(Icons.chat_bubble, color: Colors.orange), onPressed: () => openEitaa(data['phone'])),
                      ]),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.map, color: Colors.teal), label: const Text('مسیریابی', style: TextStyle(color: Colors.teal)), onPressed: () => openMap(data['address'], data['city']), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.teal)))),
                          const SizedBox(width: 8),
                          Expanded(child: ElevatedButton.icon(onPressed: isMeasured ? null : () => _showMeasurementForm(context, doc.id, data), icon: const Icon(Icons.straighten, color: Colors.white, size: 18), label: Text(isMeasured ? 'ثبت شده' : 'ثبت ابعاد', style: const TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: isMeasured ? Colors.grey : Colors.purple))),
                        ],
                      )
                    ]
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showMeasurementForm(BuildContext context, String orderId, Map<String, dynamic> orderData) {
    List<Map<String, dynamic>> doorDetails = List<Map<String, dynamic>>.from(orderData['doorDetails'] ?? []);
    List<TextEditingController> heightControllers = [];
    List<TextEditingController> widthControllers = [];
    List<String> directions = [];
    List<String> types = [];

    if (doorDetails.isEmpty) { int qty = int.tryParse(orderData['qty'].toString()) ?? 1; for (int i = 0; i < qty; i++) { doorDetails.add({'type': 'درب', 'qty': 1}); } }

    for (var detail in doorDetails) { int count = int.tryParse(detail['qty'].toString()) ?? 1; for (int i = 0; i < count; i++) { heightControllers.add(TextEditingController()); widthControllers.add(TextEditingController()); directions.add('راست'); types.add(detail['type'] ?? 'نامشخص'); } }

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('📏 فرم ثبت ابعاد درب‌ها', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal)),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.builder(
                        shrinkWrap: true, itemCount: heightControllers.length,
                        itemBuilder: (context, index) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('درب ${index + 1} - نوع: ${types[index]}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  Row(
                                    children: [
                                      Expanded(child: TextField(controller: heightControllers[index], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ارتفاع (cm)'))),
                                      const SizedBox(width: 8),
                                      Expanded(child: TextField(controller: widthControllers[index], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عرض (cm)'))),
                                      const SizedBox(width: 8),
                                      DropdownButton<String>(value: directions[index], items: ['راست', 'چپ'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (val) { setModalState(() { directions[index] = val!; }); })
                                    ],
                                  )
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: ElevatedButton(
                        onPressed: () async {
                          List<Map<String, dynamic>> measurements = [];
                          for (int i = 0; i < heightControllers.length; i++) { if (heightControllers[i].text.isNotEmpty && widthControllers[i].text.isNotEmpty) { measurements.add({'type': types[i], 'height': heightControllers[i].text, 'width': widthControllers[i].text, 'direction': directions[i], 'note': ''}); } }
                          if (measurements.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حداقل ابعاد یک درب را وارد کنید'), backgroundColor: Colors.red)); return; }
                          try { await FirebaseFirestore.instance.collection('orders').doc(orderId).update({'measurements': measurements, 'status': 'measured'}); if (context.mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ ابعاد ذخیره شد'), backgroundColor: Colors.green)); } } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red)); }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(double.infinity, 50)),
                        child: const Text('💾 ذخیره ابعاد', style: TextStyle(color: Colors.white, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class MeasurerProfileTab extends StatelessWidget {
  final String measurerId;
  const MeasurerProfileTab({super.key, required this.measurerId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('measurers').doc(measurerId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        var data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) return const Center(child: Text('اطلاعات یافت نشد'));

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const CircleAvatar(radius: 50, backgroundColor: Colors.purple, child: Icon(Icons.straighten, size: 50, color: Colors.white)),
              const SizedBox(height: 16),
              Text(data['name'] ?? 'بدون نام', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('اندازه‌گیر متخصص', style: TextStyle(color: Colors.grey, fontSize: 14)),
              const SizedBox(height: 30),
              Card(
                child: Column(
                  children: [
                    ListTile(leading: const Icon(Icons.phone, color: Colors.purple), title: const Text('شماره تماس'), subtitle: Text(data['phone'] ?? 'ثبت نشده')),
                    const Divider(height: 1),
                    ListTile(leading: const Icon(Icons.location_city, color: Colors.purple), title: const Text('شهر فعالیت'), subtitle: Text(data['city'] ?? 'ثبت نشده')),
                    const Divider(height: 1),
                    ListTile(leading: const Icon(Icons.home, color: Colors.purple), title: const Text('آدرس'), subtitle: Text(data['address'] ?? 'ثبت نشده')),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () { Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const LoginScreen())); }, icon: const Icon(Icons.logout, color: Colors.white), label: const Text('خروج از حساب کاربری', style: TextStyle(fontSize: 16, color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(0, 50)))),
            ],
          ),
        );
      },
    );
  }
}

class MeasurerReportScreen extends StatelessWidget {
  final String measurerId;
  const MeasurerReportScreen({super.key, required this.measurerId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('گزارش کارکرد من'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('orders').where('measurerId', isEqualTo: measurerId).where('status', isEqualTo: 'done').snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          var doneOrders = snap.data?.docs ?? [];
          int totalDone = doneOrders.length;

          return Column(
            children: [
              Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: const BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20))), child: Column(children: [const Text('تعداد کل پروژه‌های اندازه‌گیری‌شده', style: TextStyle(color: Colors.white70, fontSize: 14)), const SizedBox(height: 8), Text('$totalDone', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)), const Icon(Icons.straighten, color: Colors.white, size: 30)])),
              const Padding(padding: EdgeInsets.all(16.0), child: Text('لیست پروژه‌ها', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.teal))),
              Expanded(
                child: doneOrders.isEmpty ? const Center(child: Text('هنوز هیچ پروژه‌ای را اندازه‌گیری نکرده‌اید.')) : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12), itemCount: doneOrders.length,
                  itemBuilder: (context, i) {
                    var data = doneOrders[i].data() as Map<String, dynamic>;
                    return Card(elevation: 1, margin: const EdgeInsets.only(bottom: 8), child: ListTile(leading: const CircleAvatar(backgroundColor: Colors.orange, child: Icon(Icons.straighten, color: Colors.white)), title: Text(data['carpenter'] ?? 'مشتری', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${data['city']} - ${data['door']}'), trailing: const Icon(Icons.check, color: Colors.green)));
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}