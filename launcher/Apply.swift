import Foundation
// Each row references a line of the verified original, or supplies a replacement.
let args=CommandLine.arguments
guard args.count == 3 else { exit(64) }
let original=try Data(contentsOf:URL(fileURLWithPath:args[1])).split(separator:10,omittingEmptySubsequences:false)
let patch=try Data(contentsOf:URL(fileURLWithPath:args[2]))
var result=Data()
for op in patch.split(separator:10) {
    if op.first==43 {result.append(contentsOf:op.dropFirst())}
    else {
        guard let i = Int(String(decoding:op,as:UTF8.self)), original.indices.contains(i) else { exit(65) }
        result.append(contentsOf:original[i])
    }
    result.append(10)
}
try result.write(to:URL(fileURLWithPath:args[1]),options:.atomic)
