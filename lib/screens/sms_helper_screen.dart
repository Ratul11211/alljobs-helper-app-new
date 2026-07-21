import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/local_storage_service.dart';
import '../models/user_profile.dart';
import 'dart:async';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
class SmsHelperScreen extends StatefulWidget {
  const SmsHelperScreen({super.key});

  @override
  State<SmsHelperScreen> createState() => _SmsHelperScreenState();
}


class _SmsHelperScreenState extends State<SmsHelperScreen> {
  UserProfile? _profile;
  String _selectedPackage = 'P0';
  String _userId = '';
  String _pinReplyText = '';
  String _extractedPin = '';

  final _userIdCtrl = TextEditingController();
  final _pinReplyCtrl = TextEditingController();
  
  late StreamSubscription _intentDataStreamSubscription;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    
    // Listen to text sharing while app is in memory
    _intentDataStreamSubscription = ReceiveSharingIntent.instance.getMediaStream().listen((List<SharedMediaFile> value) {
      // Actually receive_sharing_intent v1.5+ might use getTextStream() or getMediaStream() depending on version.
      // Wait, let's use the new syntax if it's ^1.5. For text, it's often handled via getMediaStream() in new versions or getInitialText/getTextStream in older ones.
    }, onError: (err) {
      print("getIntentDataStream error: $err");
    });
    
    // We will use the correct api for receive_sharing_intent v1.5+ which uses SharedMediaFile
    _setupSharingIntent();
  }
  
  void _setupSharingIntent() {
    // For sharing or opening urls/text coming from outside the app while the app is in the memory
    _intentDataStreamSubscription = ReceiveSharingIntent.instance.getMediaStream().listen((List<SharedMediaFile> value) {
      if (value.isNotEmpty && value.first.type == SharedMediaType.text) {
        _handleSharedText(value.first.path); // path contains the text in v1.5+ for TEXT type
      }
    }, onError: (err) {
      print("getIntentDataStream error: $err");
    });

    // For sharing or opening urls/text coming from outside the app while the app is closed
    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty && value.first.type == SharedMediaType.text) {
        _handleSharedText(value.first.path);
      }
    });
  }
  
  void _handleSharedText(String text) {
    setState(() {
      _pinReplyCtrl.text = text;
    });
    _extractPin();
  }

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await LocalStorageService().loadProfile();
    setState(() => _profile = profile);
  }

  void _extractPin() {
    final text = _pinReplyCtrl.text;
    // Extract PIN from SMS reply like "...Your PIN is 12345678..."
    final pinRegex = RegExp(r'PIN\s+is\s+([A-Z0-9]+)', caseSensitive: false);
    final match = pinRegex.firstMatch(text);
    if (match != null) {
      setState(() => _extractedPin = match.group(1) ?? '');
    } else {
      // Try to find 8 digit number
      final numRegex = RegExp(r'\b([0-9]{6,10})\b');
      final numMatch = numRegex.firstMatch(text);
      if (numMatch != null) {
        setState(() => _extractedPin = numMatch.group(1) ?? '');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN খুঁজে পাওয়া যায়নি। SMS টি সম্পূর্ণ paste করুন')),
        );
      }
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('কপি হয়েছে: $text'),
        backgroundColor: const Color(0xFF1B6B3A),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = _userIdCtrl.text.trim();
    final sms1 = uid.isNotEmpty
        ? 'ALLJOBS $_selectedPackage $uid'
        : 'ALLJOBS $_selectedPackage <আপনার User ID>';
    final sms2 = _extractedPin.isNotEmpty
        ? 'ALLJOBS YES $_extractedPin'
        : 'ALLJOBS YES <PIN>';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B6B3A),
        automaticallyImplyLeading: false,
        title: Text('📱 SMS হেল্পার',
            style: GoogleFonts.notoSansBengali(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5EE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1B6B3A).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF1B6B3A), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'সকল SMS অবশ্যই Teletalk নম্বর থেকে পাঠাতে হবে',
                      style: GoogleFonts.notoSansBengali(
                          fontSize: 12, color: const Color(0xFF1B6B3A)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Step 1: Package selection & User ID
            _buildStepCard(
              step: '১',
              title: 'প্রথম SMS',
              color: const Color(0xFF1B6B3A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('প্যাকেজ বাছাই করুন:',
                      style: GoogleFonts.notoSansBengali(
                          fontWeight: FontWeight.w500, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['P0 (Free)', 'P1', 'P2 (Tk.65)', 'P5']
                        .map((p) {
                      final code = p.split(' ')[0];
                      return ChoiceChip(
                        label: Text(p,
                            style:
                                GoogleFonts.notoSansBengali(fontSize: 12)),
                        selected: _selectedPackage == code,
                        selectedColor: const Color(0xFF1B6B3A),
                        labelStyle: TextStyle(
                            color: _selectedPackage == code
                                ? Colors.white
                                : Colors.black87),
                        onSelected: (_) =>
                            setState(() => _selectedPackage = code),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text('আপনার User ID:',
                      style: GoogleFonts.notoSansBengali(
                          fontWeight: FontWeight.w500, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _userIdCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'User ID লিখুন',
                      hintStyle:
                          TextStyle(color: Colors.grey[400], fontSize: 13),
                      filled: true,
                      fillColor: Colors.grey[50],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SmsBox(
                    label: '16222 তে পাঠান:',
                    sms: sms1,
                    onCopy: () => _copyToClipboard(sms1),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Step 2: Paste reply and extract PIN
            _buildStepCard(
              step: '২',
              title: 'Reply পেস্ট করুন',
              color: const Color(0xFF1565C0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '16222 থেকে যে reply SMS আসবে সেটি এখানে paste করুন:',
                    style: GoogleFonts.notoSansBengali(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pinReplyCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText:
                          'SMS reply এখানে paste করুন...\nExample: Your PIN is 12345678',
                      hintStyle:
                          TextStyle(color: Colors.grey[400], fontSize: 12),
                      filled: true,
                      fillColor: Colors.grey[50],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _extractPin,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: Text('PIN বের করুন',
                          style:
                              GoogleFonts.notoSansBengali(fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  if (_extractedPin.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green[300]!),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              color: Colors.green, size: 20),
                          const SizedBox(width: 8),
                          Text('PIN পাওয়া গেছে: ',
                              style: GoogleFonts.notoSansBengali(
                                  fontSize: 13)),
                          Text(_extractedPin,
                              style: GoogleFonts.notoSansBengali(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[800])),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Step 3: Second SMS
            _buildStepCard(
              step: '৩',
              title: 'দ্বিতীয় SMS',
              color: const Color(0xFFE65100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('এই SMS পাঠালেই আবেদন সম্পন্ন হবে:',
                      style: GoogleFonts.notoSansBengali(fontSize: 13)),
                  const SizedBox(height: 10),
                  _SmsBox(
                    label: '16222 তে পাঠান:',
                    sms: sms2,
                    onCopy: _extractedPin.isNotEmpty
                        ? () => _copyToClipboard(sms2)
                        : null,
                    dimmed: _extractedPin.isEmpty,
                  ),
                  if (_extractedPin.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '⬆️ আগে Step ২ থেকে PIN বের করুন',
                        style: GoogleFonts.notoSansBengali(
                            fontSize: 12, color: Colors.grey[500]),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Renewal section
            _buildStepCard(
              step: '🔄',
              title: 'Renewal (পুনরায় নিবন্ধন)',
              color: Colors.purple,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('প্যাকেজ renewal করতে:',
                      style: GoogleFonts.notoSansBengali(fontSize: 13)),
                  const SizedBox(height: 8),
                  _SmsBox(
                    label: '16222 তে পাঠান:',
                    sms: uid.isNotEmpty
                        ? 'ALLJOBS RENEW $_selectedPackage $uid'
                        : 'ALLJOBS RENEW $_selectedPackage <User ID>',
                    onCopy: uid.isNotEmpty
                        ? () => _copyToClipboard(
                            'ALLJOBS RENEW $_selectedPackage $uid')
                        : null,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStepCard({
    required String step,
    required String title,
    required Color color,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(step,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 10),
                Text(title,
                    style: GoogleFonts.notoSansBengali(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: color)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _SmsBox extends StatelessWidget {
  final String label;
  final String sms;
  final VoidCallback? onCopy;
  final bool dimmed;

  const _SmsBox({
    required this.label,
    required this.sms,
    this.onCopy,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.notoSansBengali(
                fontSize: 12, color: Colors.grey[600])),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: dimmed ? Colors.grey[100] : const Color(0xFF0F3D22),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(sms,
                    style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: dimmed ? Colors.grey[400] : Colors.white,
                        letterSpacing: 1)),
              ),
              if (onCopy != null)
                GestureDetector(
                  onTap: onCopy,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.copy_rounded,
                        color: Colors.white, size: 16),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
