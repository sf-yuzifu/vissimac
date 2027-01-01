import Foundation
// Each row references a line of the verified original, or supplies a replacement.
let args=CommandLine.arguments
let original=try Data(contentsOf:URL(fileURLWithPath:args[1])).split(separator:10,omittingEmptySubsequences:false)
let patch=try Data(contentsOf:URL(fileURLWithPath:args[2]))
var result=Data()
for op in patch.split(separator:10) {
    if op.first==43 {result.append(contentsOf:op.dropFirst())}
    else {result.append(contentsOf:original[Int(String(decoding:op,as:UTF8.self))!])}
    result.append(10)
}
try result.write(to:URL(fileURLWithPath:args[1]),options:.atomic)
