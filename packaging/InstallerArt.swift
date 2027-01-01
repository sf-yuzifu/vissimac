import AppKit
let art = NSImage(contentsOfFile:CommandLine.arguments[1])!
let size = NSSize(width:720,height:460)
func ink(_ hex:Int, _ alpha:CGFloat = 1) -> NSColor {
    NSColor(srgbRed:CGFloat(hex>>16)/255,green:CGFloat(hex>>8&255)/255,blue:CGFloat(hex&255)/255,alpha:alpha)
}
for scale in 1...2 {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:720*scale,pixelsHigh:460*scale,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let context=NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current=context
    context.imageInterpolation = .high
    let cg=context.cgContext
    cg.scaleBy(x:CGFloat(scale),y:CGFloat(scale))
    ink(0xfafaff).setFill();NSRect(origin:.zero,size:size).fill()
    art.draw(in:NSRect(x:0,y:0,width:720,height:405))
    NSGradient(colors:[ink(0xfafaff,0),ink(0xfafaff,0.98),ink(0xffffff)])!.draw(in:NSRect(x:0,y:155,width:720,height:305),angle:90)
    func line(_ text:String,_ top:CGFloat,_ font:NSFont,_ color:Int,_ tracking:CGFloat){
        let t=NSAttributedString(string:text,attributes:[.font:font,.foregroundColor:ink(color),.kern:tracking])
        t.draw(at:NSPoint(x:round(360-t.size().width/2),y:460-top-t.size().height))
    }
    line("VissiMac",28,.systemFont(ofSize:30,weight:.semibold),0x251e40,-0.7)
    line("Drag to Applications  ·  拖入「应用程序」",73,.systemFont(ofSize:15,weight:.regular),0x605b73,0.2)
    let arrow=NSBezierPath();arrow.lineCapStyle = .round;arrow.lineJoinStyle = .round;arrow.lineWidth=5
    arrow.move(to:.init(x:329,y:282));arrow.line(to:.init(x:391,y:282))
    arrow.move(to:.init(x:375,y:298));arrow.line(to:.init(x:391,y:282));arrow.line(to:.init(x:375,y:266))
    ink(0x7961bf).setStroke();arrow.stroke()
    NSGraphicsContext.restoreGraphicsState();rep.size=size
    try rep.tiffRepresentation(using:.lzw,factor:1)!.write(to:URL(fileURLWithPath:CommandLine.arguments[scale+1]))
}
