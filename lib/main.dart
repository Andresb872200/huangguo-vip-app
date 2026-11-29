import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const DiagnosticApp());

class DiagnosticApp extends StatelessWidget {
  const DiagnosticApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '黄果短剧诊断版',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.amber,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<dynamic> dramas = [];
  bool loading = true;
  String status = '';
  String source = '';

  final hosts = [
    'https://huangguoai.com',
    'https://ctb09.ir95e08v.cc',
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      status = '正在连接服务器';
    });

    String error = '未取得有效数据';

    for (final host in hosts) {
      try {
        final response = await http.get(
          Uri.parse('$host/api/videos?page=1'),
          headers: {'Accept': 'application/json'},
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode != 200) {
          error = 'HTTP ${response.statusCode}';
          continue;
        }

        final data = jsonDecode(response.body);
        final items = data['data']?['items'];

        if (items is List) {
          if (!mounted) return;
          setState(() {
            dramas = items;
            source = host;
            status = '列表连接成功：${items.length}条';
            loading = false;
          });
          return;
        }
        error = '返回数据格式异常';
      } on TimeoutException {
        error = '服务器连接超时';
      } catch (e) {
        error = '请求异常：${e.runtimeType}';
      }
    }

    if (!mounted) return;
    setState(() {
      loading = false;
      status = error;
    });
  }

  Widget cover(dynamic item) {
    final raw = item['cover']?.toString() ?? '';
    final uri = Uri.tryParse(source)?.resolve(raw);

    if (raw.isEmpty || uri == null ||
        uri.scheme != 'https') {
      return placeholder('封面地址无效');
    }

    return Image.network(
      uri.toString(),
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) {
        return placeholder('封面加载失败');
      },
    );
  }

  Widget placeholder(String message) {
    return Container(
      width: double.infinity,
      color: Colors.grey.shade200,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined,
                size: 32),
            const SizedBox(height: 8),
            Text(message),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('黄果短剧 V1.1 诊断版'),
        actions: [
          IconButton(
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.amber.shade100,
            padding: const EdgeInsets.all(12),
            child: Text(status),
          ),
          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator())
                : dramas.isEmpty
                    ? Center(
                        child: FilledButton(
                          onPressed: load,
                          child: const Text('重新连接'),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 220,
                          childAspectRatio: 0.68,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: dramas.length,
                        itemBuilder: (context, index) {
                          final item = dramas[index];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      DetailPage(item: item),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Expanded(child: cover(item)),
                                  Padding(
                                    padding:
                                        const EdgeInsets.all(8),
                                    child: Column(
                                      children: [
                                        Text(
                                          '${item['title'] ?? '未知剧名'}',
                                          maxLines: 2,
                                          overflow:
                                              TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.black87,
                                            fontWeight:
                                                FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          '评分 ${item['score'] ?? '-'}'
                                          ' · ${item['episode_count'] ?? '-'}集',
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class DetailPage extends StatefulWidget {
  final dynamic item;
  const DetailPage({super.key, required this.item});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  bool loading = true;
  String result = '正在请求详情';
  String description = '';

  @override
  void initState() {
    super.initState();
    diagnose();
  }

  Future<void> diagnose() async {
    setState(() {
      loading = true;
      result = '正在请求详情';
      description = '';
    });

    try {
      final id = widget.item['id'];
      final response = await http.get(
        Uri.parse('https://huangguoai.com/video/$id/'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        result = '详情请求失败：HTTP ${response.statusCode}';
      } else {
        final match = RegExp(
          r'<script[^>]*id="videoInitialData"[^>]*>(.*?)</script>',
        ).firstMatch(response.body);

        if (match == null) {
          result = 'HTTP 200，但未找到预期详情数据。'
              '\n可能是页面结构变化或访问限制。';
        } else {
          final data = jsonDecode(match.group(1)!);
          description = '${data['description'] ?? ''}';
          result = 'HTTP 200，详情数据解析成功。';
        }
      }
    } on TimeoutException {
      result = '请求超时：服务器10秒内未响应。';
    } catch (e) {
      result = '详情读取异常：${e.runtimeType}';
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.item['title'] ?? '详情诊断'}'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator()
              else
                const Icon(Icons.info_outline, size: 48),
              const SizedBox(height: 16),
              const Text(
                '网络诊断结果',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(result, textAlign: TextAlign.center),
              if (description.isNotEmpty)
                Text(description),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: loading ? null : diagnose,
                icon: const Icon(Icons.refresh),
                label: const Text('重新检测'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
