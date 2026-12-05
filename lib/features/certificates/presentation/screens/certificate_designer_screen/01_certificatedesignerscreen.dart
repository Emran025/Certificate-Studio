part of '../certificate_designer_screen.dart';

class CertificateDesignerScreen extends StatefulWidget {
  const CertificateDesignerScreen({
    super.key,
    required this.database,
    required this.projectId,
    required this.projectName,
    this.fieldRenderer = const FlutterCertificateCanvasFieldRenderer(),
    this.colorSampler,
  });

  final AppDatabase database;
  final String projectId;
  final String projectName;
  final CertificateCanvasFieldRenderer fieldRenderer;
  final DesignerCanvasColorSampler? colorSampler;

  @override
  State<CertificateDesignerScreen> createState() =>
      _CertificateDesignerScreenState();
}

final class _SaveIntent extends Intent {
  const _SaveIntent();
}
