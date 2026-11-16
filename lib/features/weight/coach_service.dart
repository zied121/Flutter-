import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:main_app/core/app_config.dart';

import 'rag_knowledge_base.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String>? retrievedSources; // Fiches RAG extraites

  ChatMessage({
    required this.text,
    required this.isUser,
    DateTime? timestamp,
    this.retrievedSources,
  }) : timestamp = timestamp ?? DateTime.now();
}

class CoachFacts {
  final double? weightKg;
  final String? goalLabel;
  final double? targetKg;
  final String? planLabel;
  final int? kcalTarget;
  final double? proteinTargetG;
  final int kcalToday;
  final double proteinTodayG;
  final int mealCount;
  final int activityMinutes;

  const CoachFacts({
    this.weightKg,
    this.goalLabel,
    this.targetKg,
    this.planLabel,
    this.kcalTarget,
    this.proteinTargetG,
    this.kcalToday = 0,
    this.proteinTodayG = 0,
    this.mealCount = 0,
    this.activityMinutes = 0,
  });

  int? get kcalLeft => kcalTarget == null ? null : kcalTarget! - kcalToday;

  double? get proteinLeft =>
      proteinTargetG == null ? null : proteinTargetG! - proteinTodayG;
}

String coachGreeting(CoachFacts facts) {
  final hour = DateTime.now().hour;
  final hello = hour < 18 ? 'Bonjour' : 'Bonsoir';
  final lines = <String>['$hello. Voici où vous en êtes.'];
  if (facts.weightKg != null) {
    final goal = facts.targetKg == null
        ? ''
        : ', objectif ${facts.targetKg!.toStringAsFixed(1)} kg';
    lines.add('Poids : **${facts.weightKg!.toStringAsFixed(1)} kg**$goal.');
  } else {
    lines.add('Aucune pesée pour l\'instant. Ajoutez-en une dans Suivi.');
  }
  if (facts.kcalTarget != null) {
    final left = facts.kcalLeft!;
    final kcalLine = left >= 0
        ? 'Il reste **$left kcal** sur ${facts.kcalTarget}.'
        : 'La cible du jour est dépassée de **${-left} kcal**.';
    lines.add(kcalLine);
  }
  if (facts.proteinTargetG != null) {
    lines.add(
      'Protéines : **${facts.proteinTodayG.round()} g** sur ${facts.proteinTargetG!.round()} g.',
    );
  }
  if (facts.mealCount == 0) {
    lines.add('Le journal du jour est encore vide.');
  }
  lines.add(
    'Demandez un repas pour ce soir, un plan de 7 jours, ou quoi faire après un écart.',
  );
  return lines.join('\n\n');
}

String localCoachReply({
  required CoachFacts facts,
  required String question,
  List<RagDocument> notes = const [],
}) {
  final q = question.toLowerCase();
  final parts = <String>[];

  if (_asksStatus(q)) {
    parts.add(_statusAnswer(facts));
  } else if (_asksMeal(q)) {
    parts.add(_mealAnswer(facts));
  } else if (_asksPlan(q)) {
    parts.add(_planAnswer(facts));
  } else if (_asksSlip(q)) {
    parts.add(_slipAnswer(facts));
  } else if (_asksPlateau(q)) {
    parts.add(_plateauAnswer(facts));
  } else {
    parts.add(_statusAnswer(facts));
    if (notes.isNotEmpty) {
      parts.add('**${notes.first.title}**\n${notes.first.content}');
    }
  }

  parts.add(_nextSteps(facts, q));
  return parts.join('\n\n');
}

bool _asksStatus(String q) =>
    q.contains('progrès') ||
    q.contains('progres') ||
    q.contains('analyse') ||
    q.contains('où j') ||
    q.contains('ou j') ||
    q.contains('statut') ||
    q.contains('bilan');

bool _asksMeal(String q) =>
    q.contains('manger') ||
    q.contains('repas') ||
    q.contains('soir') ||
    q.contains('déjeuner') ||
    q.contains('dejeuner') ||
    q.contains('recette') ||
    q.contains('idée') ||
    q.contains('idee');

bool _asksPlan(String q) =>
    q.contains('plan') || q.contains('semaine') || q.contains('7 jour');

bool _asksSlip(String q) =>
    q.contains('écart') ||
    q.contains('ecart') ||
    q.contains('craqu') ||
    q.contains('gros repas') ||
    q.contains('restaurant');

bool _asksPlateau(String q) =>
    q.contains('plateau') ||
    q.contains('stagn') ||
    q.contains('bloqu') ||
    q.contains('bouge');

String _kg(double value) => '${value.toStringAsFixed(1)} kg';

String _statusAnswer(CoachFacts facts) {
  final lines = <String>['**Votre point**'];
  if (facts.weightKg == null) {
    lines.add('Je n\'ai pas de pesée. Le bilan reste incomplet sans elle.');
  } else if (facts.targetKg != null && facts.goalLabel != null) {
    lines.add(
      'Vous êtes à ${_kg(facts.weightKg!)}, pour un objectif ${facts.goalLabel} de ${_kg(facts.targetKg!)}.',
    );
  } else {
    lines.add(
      'Vous êtes à ${_kg(facts.weightKg!)}. L\'objectif de poids n\'est pas encore défini.',
    );
  }
  if (facts.planLabel != null) {
    lines.add('Le plan est ${facts.planLabel}.');
  }
  if (facts.kcalTarget != null) {
    final left = facts.kcalLeft!;
    lines.add(
      left >= 0
          ? 'Aujourd\'hui : ${facts.kcalToday} kcal notées, il reste $left kcal.'
          : 'Aujourd\'hui : ${facts.kcalToday} kcal notées, soit ${-left} kcal au-dessus de la cible.',
    );
  }
  if (facts.proteinTargetG != null) {
    final left = facts.proteinLeft!;
    lines.add(
      left > 5
          ? 'Protéines : ${facts.proteinTodayG.round()} g, il manque encore ${left.round()} g.'
          : 'Protéines : ${facts.proteinTodayG.round()} g, la cible du jour est atteinte.',
    );
  }
  if (facts.mealCount == 0) {
    lines.add(
      'Aucun repas n\'est noté aujourd\'hui, donc ces calories valent 0.',
    );
  }
  lines.add('Activité notée : ${facts.activityMinutes} min.');
  return lines.join('\n');
}

String _mealAnswer(CoachFacts facts) {
  final room = facts.kcalLeft;
  final protein = facts.proteinLeft;
  final size = room == null
      ? 'une assiette normale'
      : room < 400
      ? 'une assiette légère'
      : room < 700
      ? 'une assiette moyenne'
      : 'une assiette complète';
  final proteinBit = protein != null && protein > 15
      ? ' Gardez une part de protéines d\'environ ${protein.clamp(20, 40).round()} g, il en manque ${protein.round()} g.'
      : ' Les protéines du jour sont déjà bien avancées.';
  return '**Pour le prochain repas**\n'
      'Visez $size : la moitié de légumes, un quart de protéines (poulet, poisson, œufs ou skyr), un quart de féculents.$proteinBit';
}

String _planAnswer(CoachFacts facts) {
  final kcal = facts.kcalTarget == null
      ? 'votre cible du jour'
      : '${facts.kcalTarget} kcal';
  return '**Les 7 prochains jours**\n'
      '1. Mangez autour de $kcal, sans descendre plus bas.\n'
      '2. Une source de protéines à chaque repas.\n'
      '3. 30 minutes de marche les jours sans séance.\n'
      '4. Deux ou trois pesées le matin, et regardez la moyenne, pas un seul chiffre.';
}

String _slipAnswer(CoachFacts facts) {
  final next = facts.kcalTarget == null
      ? 'reprenez simplement le repas suivant, normal.'
      : 'demain, revenez vers ${facts.kcalTarget} kcal, sans sauter de repas.';
  return '**Après un écart**\n'
      'Un repas trop copieux ne remet pas le compteur à zéro. Le poids du lendemain monte surtout à cause du sel et de l\'eau. Ce soir ou demain, $next';
}

String _plateauAnswer(CoachFacts facts) {
  final weight = facts.weightKg == null
      ? 'Sans pesées régulières, un plateau est difficile à voir.'
      : 'Autour de ${_kg(facts.weightKg!)}, une semaine stable est fréquente.';
  return '**Si le poids ne bouge plus**\n'
      '$weight Tant que les repas restent proches de la cible, ne coupez pas les calories d\'un coup. Comparez la moyenne de la semaine, pas la pesée d\'un matin.';
}

String _nextSteps(CoachFacts facts, String q) {
  final steps = <String>[];
  if (facts.weightKg == null) {
    steps.add('Ajoutez une pesée dans Suivi.');
  }
  if (facts.mealCount == 0 && !_asksMeal(q)) {
    steps.add('Notez le prochain repas dans le journal.');
  }
  if (facts.activityMinutes < 20) {
    steps.add('Marchez 20 à 30 minutes aujourd\'hui.');
  }
  if (facts.proteinLeft != null && facts.proteinLeft! > 20) {
    steps.add('Ajoutez une portion de protéines au prochain repas.');
  }
  if (steps.isEmpty) {
    steps.add(
      'Gardez le même rythme demain : repas notés, et une pesée dans les prochains jours.',
    );
  }
  return '**Ensuite**\n${steps.map((step) => '• $step').join('\n')}';
}

class CoachService {
  static const _model = AppConfig.geminiModel;

  static const _system = '''
Tu es le coach NutriLens. Tu parles français, simplement, comme un coach qui connaît déjà le dossier de la personne.

Comment répondre :
1. Réponds d'abord à la question, en une ou deux phrases.
2. Utilise les chiffres du contexte réel. N'invente jamais un poids, des calories ou une pesée qui n'y figurent pas. S'il manque une donnée, dis-le.
3. Les fiches de référence sont un rappel, pas un texte à recopier.
4. Termine par deux ou trois actions concrètes pour aujourd'hui, en puces.
5. Reste bref. Mets les titres importants en **gras**.
6. Pas de diagnostic. En cas de douleur, de malaise ou de question médicale, oriente vers un professionnel de santé.
7. Si la question n'a rien à voir avec l'alimentation, le poids ou l'activité, ramène poliment la conversation à ce suivi.
''';

  bool get hasCredentials => AppConfig.hasGeminiKey;

  /// Pipeline RAG avec contrôle strict de la température pour éviter la moindre hallucination.
  Future<({String responseText, List<String> sources})> chat({
    required String contextSummary,
    required CoachFacts facts,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final retrievedDocs = RagKnowledgeBase.search(userMessage, topK: 1);
    final sources = retrievedDocs.map((d) => d.title).toList();

    if (!hasCredentials) {
      return (
        responseText: localCoachReply(
          facts: facts,
          question: userMessage,
          notes: retrievedDocs,
        ),
        sources: sources,
      );
    }

    try {
      final contents = <Map<String, dynamic>>[];

      // Initialisation
      contents.add({
        'role': 'user',
        'parts': [
          {
            'text':
                'Initialisation du fil de discussion avec le coach NutriLens.',
          },
        ],
      });

      contents.add({
        'role': 'model',
        'parts': [
          {
            'text': 'Bonjour ! Je suis votre coach NutriLens. Je suis prêt à analyser vos données et à répondre à vos questions.',
          },
        ],
      });

      // Historique de discussion
      for (final msg in history) {
        contents.add({
          'role': msg.isUser ? 'user' : 'model',
          'parts': [
            {'text': msg.text},
          ],
        });
      }

      // 🧠 ÉTAPE 2 & 3 : AUGMENTATION ET GÉNÉRATION DÉTERMINISTE (Prompt enrichi)
      final userPromptWithRag = StringBuffer()
        ..writeln('=== CONTEXTE REEL DE L\'UTILISATEUR ===')
        ..writeln(contextSummary);

      if (retrievedDocs.isNotEmpty) {
        userPromptWithRag.writeln(
          '\n=== FICHES DE REFERENCE DE LA BASE RAG NUTRILENS ===',
        );
        for (final doc in retrievedDocs) {
          userPromptWithRag.writeln('• [${doc.title}] : ${doc.content}');
        }
      }

      userPromptWithRag.writeln('\n=== QUESTION DE L\'UTILISATEUR ===');
      userPromptWithRag.writeln(userMessage);
      userPromptWithRag.writeln(
        '\nRépondez à la question. Citez les chiffres du contexte quand ils servent la réponse. Ne recopiez pas les fiches.',
      );

      contents.add({
        'role': 'user',
        'parts': [
          {'text': userPromptWithRag.toString()},
        ],
      });

      final res = await http
          .post(
            Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent',
            ),
            headers: {
              'content-type': 'application/json',
              'x-goog-api-key': AppConfig.geminiApiKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': _system},
                ],
              },
              'contents': contents,
              'generationConfig': {
                'temperature': 0.4,
                'topP': 0.9,
                'maxOutputTokens': 700,
              },
            }),
          )
          .timeout(const Duration(seconds: 40));

      if (res.statusCode != 200) {
        return (
          responseText: localCoachReply(
            facts: facts,
            question: userMessage,
            notes: retrievedDocs,
          ),
          sources: sources,
        );
      }

      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final parts =
          (data['candidates'] as List).first['content']['parts'] as List;
      final text = parts
          .map((p) => (p as Map<String, dynamic>)['text'] as String? ?? '')
          .join('\n')
          .trim();

      final responseText = text.isEmpty
          ? localCoachReply(
              facts: facts,
              question: userMessage,
              notes: retrievedDocs,
            )
          : text;

      return (responseText: responseText, sources: sources);
    } catch (_) {
      return (
        responseText: localCoachReply(
          facts: facts,
          question: userMessage,
          notes: retrievedDocs,
        ),
        sources: sources,
      );
    }
  }
}
