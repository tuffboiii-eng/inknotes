import 'scan_camera.dart';

ScanCamera createScanCamera() =>
    throw const ScanCameraException(CameraIssue.unsupported);
