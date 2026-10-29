import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// =============================================================================
// MODELLO
// =============================================================================
class CorsoStudi {
  final String codice; // es. "0842"
  final String? cdsId; // in realtà è il RegDidId (es. 33147), usato dall'API insegnamenti
  final String nome;
  final String tipo; // 'Triennale' | 'Magistrale'
  final String dipartimentoId;
  final String dipartimentoNome;

  CorsoStudi({
    required this.codice,
    this.cdsId,
    required this.nome,
    required this.tipo,
    required this.dipartimentoId,
    required this.dipartimentoNome,
  });

  Map<String, dynamic> toJson() => {
        'codice': codice,
        'cdsId': cdsId,
        'nome': nome,
        'tipo': tipo,
        'dipartimentoId': dipartimentoId,
        'dipartimentoNome': dipartimentoNome,
      };

  factory CorsoStudi.fromJson(Map<String, dynamic> j) => CorsoStudi(
        codice: j['codice'],
        cdsId: j['cdsId'],
        nome: j['nome'],
        tipo: j['tipo'],
        dipartimentoId: j['dipartimentoId'],
        dipartimentoNome: j['dipartimentoNome'],
      );
}

// =============================================================================
// SERVICE
// =============================================================================
class UnicalApiService {
  static const String _base = 'https://storage.portale.unical.it';
  static const String _cdsUrl = '$_base/api/ricerca/cds/?format=json';

  static const String _cacheKey = 'unical_corsi_cache_v4';
  static const String _cacheTimeKey = 'unical_corsi_cache_time_v4';
  static const Duration _cacheDuration = Duration(days: 7);

  static List<CorsoStudi>? _memoryCache;
  static bool _incompleto = false; // true se qualche pagina non è stata scaricata

  // ---------------------------------------------------------------------------
  // CORSI DI STUDIO (solo triennali e magistrali), con cache
  // ---------------------------------------------------------------------------
  static Future<List<CorsoStudi>> fetchCorsi({bool forceRefresh = false}) async {
    if (!forceRefresh && _memoryCache != null) return _memoryCache!;

    final prefs = await SharedPreferences.getInstance();

    if (!forceRefresh) {
      final cached = prefs.getString(_cacheKey);
      final time = prefs.getInt(_cacheTimeKey);
      if (cached != null && time != null) {
        final age = DateTime.now()
            .difference(DateTime.fromMillisecondsSinceEpoch(time));
        if (age < _cacheDuration) {
          _memoryCache = _decodeCache(cached);
          return _memoryCache!;
        }
      }
    }

    final raw = await _downloadAll(_cdsUrl);
    final incompleto = _incompleto; // leggilo subito
    final corsi = _filtraCorsi(raw);

    if (corsi.isNotEmpty) {
      _memoryCache = corsi;
      if (!incompleto) {
        await prefs.setString(
            _cacheKey, json.encode(corsi.map((c) => c.toJson()).toList()));
        await prefs.setInt(
            _cacheTimeKey, DateTime.now().millisecondsSinceEpoch);
      } else {
        print('⚠️ Download incompleto: non salvo in cache');
      }
      return corsi;
    }

    // Rete assente: usa la cache scaduta se c'è
    final stale = prefs.getString(_cacheKey);
    if (stale != null) {
      _memoryCache = _decodeCache(stale);
      return _memoryCache!;
    }
    return [];
  }

  static List<CorsoStudi> _decodeCache(String s) => (json.decode(s) as List)
      .map((e) => CorsoStudi.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  static List<CorsoStudi> _filtraCorsi(List<dynamic> raw) {
    // Per ogni codice corso, tieni la riga con AcademicYear più alto
    final migliori = <String, Map>{};

    for (final item in raw) {
      if (item is! Map) continue;
      if (_tipoCorso(item) == null) continue;

      final cod = item['CdSCod']?.toString();
      if (cod == null) continue;

      final anno = int.tryParse(item['AcademicYear']?.toString() ?? '') ?? 0;
      final attuale = migliori[cod];
      final annoAttuale =
          int.tryParse(attuale?['AcademicYear']?.toString() ?? '') ?? -1;

      if (attuale == null || anno > annoAttuale) {
        migliori[cod] = item;
      }
    }

    final result = <CorsoStudi>[];

    for (final item in migliori.values) {
      final cod = item['CdSCod']?.toString();
      final nome = item['CdSName']?.toString();
      final deptId = item['DepartmentId']?.toString();
      final deptName = item['DepartmentName']?.toString();
      if (cod == null || nome == null || deptId == null || deptName == null) {
        continue;
      }

      result.add(CorsoStudi(
        codice: cod,
        cdsId: item['RegDidId']?.toString(), // ID usato da studyplans-activities
        nome: nome,
        tipo: _tipoCorso(item)!,
        dipartimentoId: deptId,
        dipartimentoNome: deptName,
      ));
    }

    return result;
  }

  /// Ritorna 'Triennale', 'Magistrale' oppure null se il corso va scartato.
  /// Ritorna 'Triennale', 'Magistrale' oppure null se il corso va scartato.
  static String? _tipoCorso(Map item) {
    final code = item['CourseType']?.toString().toUpperCase().trim();
    if (code == 'L') return 'Triennale';
    if (code == 'LM') return 'Magistrale';
    if (code == 'CU' || code == 'LMCU') return 'Ciclo Unico'; // Eventuale controllo sul codice breve

    // Fallback sulla descrizione testuale
    final d = (item['CourseTypeDescription'] ?? '').toString().toLowerCase();
    
    // CAMBIA QUESTO: da return null a return 'Ciclo Unico'
    if (d.contains('ciclo unico')) return 'Ciclo Unico'; 
    
    if (d.contains('magistrale')) return 'Magistrale';
    if (d.contains('laurea')) return 'Triennale';
    return null;
  }

  // ---------------------------------------------------------------------------
  // INSEGNAMENTI di un corso di studi
  // ---------------------------------------------------------------------------
  static Future<List<Map<String, dynamic>>> fetchInsegnamenti(
      CorsoStudi corso) async {
    if (corso.cdsId == null) {
      print('⚠️ cdsId mancante per ${corso.nome}');
      return [];
    }

    final uri = Uri.parse(
        '$_base/api/ricerca/cds/${corso.cdsId}/studyplans-activities/?lang=it');

    final data = await _getJson(uri);
    if (data == null) {
      print('❌ Nessuna risposta da $uri');
      return [];
    }

    // Pagine successive, se presenti
    final pagine = <dynamic>[data['_list'] ?? data];
    final totale = int.tryParse('${data['total_pages']}') ?? 1;
    for (int p = 2; p <= totale; p++) {
      final extra = await _getJson(Uri.parse('${uri.toString()}&page=$p'));
      if (extra != null) pagine.add(extra['_list'] ?? extra);
    }
    final root = pagine.length == 1 ? pagine.first : pagine;

    // --- DEBUG (da togliere dopo) ---
    print('Pagine scaricate: ${pagine.length} (total_pages: $totale)');
    _debugStruttura(root);
    _debugCerca(root, 'web');

    final attivita = <Map<String, dynamic>>[];
    _raccogliAttivita(root, attivita, {});

    print('Attività trovate: ${attivita.length}');
    for (final a in attivita.take(6)) {
      print('PERCORSO: ${a['_path']}  →  ${a['StudyActivityName']}');
    }

    final seen = <String>{};
    final result = <Map<String, dynamic>>[];

    for (final item in attivita) {
      final nome = item['StudyActivityName']?.toString().trim();
      if (nome == null || nome.isEmpty) continue;

      final codice = item['StudyActivityCod']?.toString() ?? '';
      final chiave = codice.isNotEmpty ? codice : nome.toLowerCase();
      if (!seen.add(chiave)) continue; // stesso insegnamento in più percorsi

      final sub = (item['AfSubModules'] is List)
          ? List<Map>.from((item['AfSubModules'] as List).whereType<Map>())
          : <Map>[];

      // CFU: dal campo diretto, altrimenti dalla prima partizione
      num? cfu = _toNum(item['StudyActivityECTS']);
      cfu ??=
          sub.isNotEmpty ? _toNum(sub.first['StudyActivityCreditValue']) : null;

      // Partizioni (es. "Cognomi A-L", "Cognomi M-Z")
      final partizioni = sub
          .map((s) => s['studyActivityPartitionDes']?.toString())
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .toList();

      final ctx = Map<String, dynamic>.from(item['_ctx'] ?? {});
      final path = List<String>.from(item['_path'] ?? []);

      result.add({
        'nome': nome,
        'codice': codice,
        'cfu': cfu,
        'ssd': _primo(item['StudyActivitySSD']),
        'semestre': _primo(item['StudyActivitySemester']),
        'obbligatorio': item['StudyActivityCompulsory'] == true,
        'partizioni': partizioni,
        'ambito':
            sub.isNotEmpty ? sub.first['StudyActivityScope']?.toString() : null,
        'tipo':
            sub.isNotEmpty ? sub.first['StudyActivityType']?.toString() : null,
        'anno': _annoDaContesto(ctx, path),
      });
    }

    result.sort((a, b) {
      final ya = int.tryParse(a['anno']?.toString() ?? '') ?? 99;
      final yb = int.tryParse(b['anno']?.toString() ?? '') ?? 99;
      if (ya != yb) return ya.compareTo(yb);
      return (a['nome'] as String).compareTo(b['nome'] as String);
    });

    print(result.map((r) => '${r['anno']} - ${r['nome']}').toList());
    return result;
  }

  static void _raccogliAttivita(
    dynamic node,
    List<Map<String, dynamic>> out,
    Map<String, dynamic> ctx, [
    List<String> path = const [],
  ]) {
    if (node is Map) {
      if (node.containsKey('StudyActivityName')) {
        out.add({
          ...Map<String, dynamic>.from(node),
          '_ctx': Map.of(ctx),
          '_path': List<String>.of(path),
        });
        // Non scendere in AfSubModules: sono partizioni, non insegnamenti
        for (final e in node.entries) {
          if (e.key == 'AfSubModules') continue;
          _raccogliAttivita(e.value, out, ctx, [...path, e.key.toString()]);
        }
        return;
      }

      // Contenitore: ricorda i suoi campi semplici per i figli
      final newCtx = Map<String, dynamic>.from(ctx);
      for (final e in node.entries) {
        final v = e.value;
        if (v is String || v is num || v is bool) newCtx[e.key.toString()] = v;
      }
      for (final e in node.entries) {
        _raccogliAttivita(e.value, out, newCtx, [...path, e.key.toString()]);
      }
    } else if (node is List) {
      for (int i = 0; i < node.length; i++) {
        _raccogliAttivita(node[i], out, ctx, [...path, '[$i]']);
      }
    }
  }

  /// Cerca l'anno di corso nei campi dei contenitori e nel percorso JSON.
  static int? _annoDaContesto(Map<String, dynamic> ctx, List<String> path) {
    // 1. Campi semplici con "year"/"anno" nel nome
    for (final k in ctx.keys) {
      final kl = k.toLowerCase();
      if ((kl.contains('year') || kl.contains('anno')) &&
          !kl.contains('cohort') &&
          !kl.contains('coorte') &&
          !kl.contains('academic')) {
        final n = int.tryParse(ctx[k].toString());
        if (n != null && n >= 1 && n <= 6) return n;
      }
    }

    // 2. Segmenti del percorso: "1", "2", "Anno 1", "year_2", "1° Anno"...
    for (final seg in path) {
      if (seg.startsWith('[')) continue; // indici di lista: ambigui
      final solo = int.tryParse(seg);
      if (solo != null && solo >= 1 && solo <= 6) return solo;

      final m = RegExp(r'(?:anno|year)\D{0,3}(\d)|(\d)\s*°?\s*(?:anno|year)',
              caseSensitive: false)
          .firstMatch(seg);
      if (m != null) return int.tryParse(m.group(1) ?? m.group(2) ?? '');
    }

    // 3. Descrizioni testuali nei valori: "1° Anno", "Year 1"
    for (final v in ctx.values) {
      if (v is String) {
        final m = RegExp(r'(\d)\s*°?\s*anno|anno\s*(\d)|year\s*(\d)',
                caseSensitive: false)
            .firstMatch(v);
        if (m != null) {
          return int.tryParse(m.group(1) ?? m.group(2) ?? m.group(3) ?? '');
        }
      }
    }
    return null;
  }

  static num? _toNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v;
    return num.tryParse(v.toString().replaceAll(',', '.'));
  }

  static String? _primo(dynamic v) {
    if (v is List && v.isNotEmpty) return v.first?.toString();
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  static String? _pick(Map item, List<String> keys) {
    for (final k in keys) {
      final v = item[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // DOWNLOAD paginato (prima pagina, poi le altre in parallelo)
  // ---------------------------------------------------------------------------
  static Future<List<dynamic>> _downloadAll(String startUrl) async {
    _incompleto = false;
    final all = <dynamic>[];

    try {
      final first = await _getJson(Uri.parse(startUrl));
      if (first == null) {
        _incompleto = true;
        return all;
      }

      // Risposta senza paginazione (lista semplice)
      if (first['_list'] is List) return List<dynamic>.from(first['_list']);

      final firstResults = (first['results'] as List?) ?? [];
      all.addAll(firstResults);

      final next = first['next']?.toString();
      if (next == null || next.isEmpty) return all;

      final count = first['count'] as int?;
      final nextUri = _normalize(next);

      // Parallelo se la paginazione è "?page=N"
      if (count != null &&
          firstResults.isNotEmpty &&
          nextUri.queryParameters.containsKey('page')) {
        final totalPages = (count / firstResults.length).ceil();
        final futures = <Future<Map<String, dynamic>?>>[];
        for (int p = 2; p <= totalPages; p++) {
          final params = Map<String, String>.from(nextUri.queryParameters);
          params['page'] = p.toString();
          futures.add(_getJson(nextUri.replace(queryParameters: params)));
        }
        for (final page in await Future.wait(futures)) {
          if (page != null && page['results'] is List) {
            all.addAll(page['results']);
          } else {
            _incompleto = true;
          }
        }
        return all;
      }

      // Fallback sequenziale
      String? url = next;
      while (url != null && url.isNotEmpty) {
        final data = await _getJson(_normalize(url));
        if (data == null) {
          _incompleto = true;
          break;
        }
        if (data['results'] is List) all.addAll(data['results']);
        url = data['next']?.toString();
      }
    } catch (e) {
      print('Errore API Unical: $e');
      _incompleto = true;
    }
    return all;
  }

  static Uri _normalize(String url) {
    if (url.startsWith('//')) return Uri.parse('https:$url');
    if (url.startsWith('http')) return Uri.parse(url);
    return Uri.parse('$_base$url');
  }

  static Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    for (int tentativo = 1; tentativo <= 3; tentativo++) {
      try {
        final response = await http
            .get(uri, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          print('HTTP ${response.statusCode} su $uri');
          return null; // errore "vero": inutile riprovare
        }

        final decoded = utf8.decode(response.bodyBytes);
        if (decoded.trim().startsWith('<')) return null;

        final data = json.decode(decoded);
        if (data is Map<String, dynamic>) return data;
        if (data is List) return {'_list': data};
        return null;
      } catch (e) {
        print('Tentativo $tentativo fallito per $uri: $e');
        if (tentativo == 3) return null;
        await Future.delayed(Duration(milliseconds: 500 * tentativo));
      }
    }
    return null;
  }
  static void _debugStruttura(dynamic node, [String path = '', int depth = 0]) {
    if (depth > 6) return;
    if (node is Map) {
      if (node.containsKey('StudyActivityName')) return;
      print('STRUTTURA $path → ${node.keys.toList()}');
      node.forEach((k, v) => _debugStruttura(v, '$path/$k', depth + 1));
    } else if (node is List) {
      print('STRUTTURA $path → lista di ${node.length}');
      for (int i = 0; i < node.length && i < 5; i++) {
        _debugStruttura(node[i], '$path[$i]', depth + 1);
      }
    }
  }

  static void _debugCerca(dynamic node, String term, [String path = '']) {
    if (node is Map) {
      node.forEach((k, v) => _debugCerca(v, term, '$path/$k'));
    } else if (node is List) {
      for (int i = 0; i < node.length; i++) {
        _debugCerca(node[i], term, '$path[$i]');
      }
    } else if (node is String && node.toLowerCase().contains(term)) {
      print('TROVATO "$node" in $path');
    }
  }
}