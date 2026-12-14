// swift-tools-version: 6.2
import PackageDescription
let package = Package(name:"Muesli", platforms:[.macOS(.v26)], dependencies:[.package(url:"https://github.com/FluidInference/FluidAudio.git",exact:"0.18.7",traits:["Diarizer"])], targets:[
.executableTarget(name:"Muesli",dependencies:["FluidAudio"]),
.testTarget(name:"MuesliTests",dependencies:["Muesli"])
],swiftLanguageModes:[.v5])
