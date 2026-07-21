import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/local_storage_service.dart';
import '../models/user_profile.dart';
import '../models/applied_job.dart';

class WebViewScreen extends StatefulWidget {
  final String url;
  final String title;

  const WebViewScreen({super.key, required this.url, required this.title});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  InAppWebViewController? _webViewController;
  bool _isLoading = true;
  double _loadingProgress = 0;
  UserProfile? _profile;

  // JavaScript to hide unwanted navbar elements
  static const String _navbarHideJs = '''
    (function() {
      function hideElements() {
        document.querySelectorAll('a, button').forEach(function(el) {
          var text = el.textContent.trim().toLowerCase();
          var href = el.getAttribute('href') || '';
          if (text.includes('become premium') || 
              href.includes('become-premium') ||
              href.includes('premium') ||
              text.includes('contact us') ||
              href.includes('contact-us') ||
              href.includes('contact') ||
              text.includes('sign in') ||
              text.includes('sign up') ||
              text.includes('signin') ||
              href.includes('sign-in') ||
              href.includes('login') && text.includes('sign')) {
            el.style.display = 'none';
            el.style.visibility = 'hidden';
          }
        });
      }
      
      hideElements();
      setTimeout(hideElements, 1000);
      setTimeout(hideElements, 2000);
      
      var observer = new MutationObserver(hideElements);
      observer.observe(document.body, { childList: true, subtree: true });
    })();
  ''';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await LocalStorageService().loadProfile();
    setState(() {
      _profile = profile;
    });
  }

  String _generateAutofillJs() {
    if (_profile == null) return '';
    
    // Very basic heuristic autofill for Teletalk forms
    return '''
      (function() {
        function fill(selectors, value) {
          if (!value) return;
          for (var i = 0; i < selectors.length; i++) {
            var el = document.querySelector(selectors[i]);
            if (el && !el.value) {
              el.value = value;
              el.dispatchEvent(new Event('input', { bubbles: true }));
              el.dispatchEvent(new Event('change', { bubbles: true }));
              break;
            }
          }
        }
        
        // Map profile fields to common Teletalk form IDs/Names
        fill(['input[name="ApplicantName"]', 'input[name="name"]', '#name'], "${_profile!.name}");
        fill(['input[name="FatherName"]', 'input[name="father_name"]', '#father_name'], "${_profile!.fathersName}");
        fill(['input[name="MotherName"]', 'input[name="mother_name"]', '#mother_name'], "${_profile!.mothersName}");
        fill(['input[name="MobileNumber"]', 'input[name="mobile"]', '#mobile'], "${_profile!.mobile}");
        fill(['input[name="Email"]', 'input[name="email"]', '#email'], "${_profile!.email}");
        fill(['input[name="NationalId"]', 'input[name="nid"]', '#nid'], "${_profile!.nid}");
        
        // Setup file input tracker
        window._lastClickedFileInput = '';
        document.querySelectorAll('input[type="file"]').forEach(function(input) {
          input.addEventListener('click', function(e) {
            window._lastClickedFileInput = input.id || input.name || '';
          });
        });
      })();
    ''';
  }

  void _saveAsAppliedJob() async {
    final orgCodeMatch = RegExp(r'alljobs\.teletalk\.com\.bd/([^/]+)').firstMatch(widget.url);
    final orgCode = orgCodeMatch != null ? orgCodeMatch.group(1)!.toUpperCase() : 'UNKNOWN';
    
    final newJob = AppliedJob(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      orgName: widget.title,
      orgCode: orgCode,
      postName: 'Applied Position',
      appliedDate: DateTime.now(),
    );
    
    final storage = LocalStorageService();
    final jobs = await storage.loadAppliedJobs();
    jobs.add(newJob);
    await storage.saveAppliedJobs(jobs);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ জবটি "আমার জবস" লিস্টে সেভ হয়েছে!'),
          backgroundColor: Color(0xFF1B6B3A),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B6B3A),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style: GoogleFonts.notoSansBengali(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
            if (_isLoading)
              Text('লোড হচ্ছে...',
                  style: GoogleFonts.notoSansBengali(
                      color: Colors.white60, fontSize: 11))
            else
              Text('alljobs.teletalk.com.bd',
                  style: const TextStyle(
                      color: Colors.white60, fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'Applied Job হিসেবে সেভ করুন',
            onPressed: _saveAsAppliedJob,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _webViewController?.reload(),
          ),
        ],
        bottom: _isLoading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _loadingProgress,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : null,
      ),
      body: InAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(widget.url)),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          useShouldOverrideUrlLoading: true,
          mediaPlaybackRequiresUserGesture: false,
          userAgent: 'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0.0.0 Mobile Safari/537.36',
        ),
        onWebViewCreated: (controller) {
          _webViewController = controller;
        },
        onLoadStart: (controller, url) {
          setState(() {
            _isLoading = true;
          });
        },
        onLoadStop: (controller, url) async {
          setState(() {
            _isLoading = false;
          });
          
          await controller.evaluateJavascript(source: _navbarHideJs);
          await controller.evaluateJavascript(source: _generateAutofillJs());
        },
        onProgressChanged: (controller, progress) {
          setState(() {
            _loadingProgress = progress / 100;
          });
        },
        shouldOverrideUrlLoading: (controller, navigationAction) async {
          var uri = navigationAction.request.url!;
          
          if (uri.toString().toLowerCase().endsWith('.pdf') || uri.toString().contains('/pdf/')) {
            // Forward PDFs to external browser or viewer
            final viewerUrl = 'https://docs.google.com/viewer?url=${Uri.encodeComponent(uri.toString())}&embedded=true';
            await controller.loadUrl(urlRequest: URLRequest(url: WebUri(viewerUrl)));
            return NavigationActionPolicy.CANCEL;
          }
          
          if (!["http", "https", "file", "chrome", "data", "javascript", "about"].contains(uri.scheme)) {
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri);
              return NavigationActionPolicy.CANCEL;
            }
          }
          return NavigationActionPolicy.ALLOW;
        },

      ),
    );
  }
}
