import QtQuick
import Quickshell.Io

// Says when a file changes, and never reads it.
FileView {
  signal changed()
  preload: false
  blockAllReads: true
  watchChanges: true
  printErrors: false
  onFileChanged: changed()
}
