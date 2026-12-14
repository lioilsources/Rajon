import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    // Portrait phone proportions (19.5:9), the shape the game is designed for.
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 420, height: 910)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.contentAspectRatio = NSSize(width: 9, height: 19.5)
    self.minSize = NSSize(width: 300, height: 650)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
