// Run from this directory with: swift Precision.swift
import CryptoKit
import Foundation
import Metal
import simd

typealias Point = SIMD3<Double>
typealias Row = SIMD4<Float>

struct Probe {
    let point, centre, right, up, normal: Row
}

struct Label {
    let direction: Int
    let metres: Double
    let microns: Int
    let cut: Bool
}

func row(_ v: Point) -> Row { Row(SIMD3<Float>(v), 0) }

// Construct paired samples in local coordinates. The sign of the offset
// gives the expected decision before any conversion to world coordinates.
func samples(direction: Int) -> ([Probe], [Label]) {
    var probes = [Probe]()
    var labels = [Label]()
    // Twelve deterministic directions on a Fibonacci sphere.
    let z = 1 - (Double(direction) + 0.5) / 6
    let theta = Double(direction) * .pi * (3 - sqrt(5.0))
    let r = sqrt(1 - z*z)
    let unit = Point(r*cos(theta), r*sin(theta), z)
    for distance in [0.25, 1.0, 3.0] {
        let centre = unit * distance
        for microns in [100, 250, 500, 1000, 2000] {
            for yaw in 0..<8 {
                for pitch in [-30, -10, 10, 30] {
                    let rotation = simd_quatd(angle: Double(yaw) * .pi / 4, axis: Point(0,1,0))
                                 * simd_quatd(angle: Double(pitch) * .pi / 180, axis: Point(1,0,0))
                    let right = row(rotation.act(Point(1,0,0)))
                    let up = row(rotation.act(Point(0,1,0)))
                    let normal = row(rotation.act(Point(0,0,1)))
                    for i in 0..<8 {
                        let t = (Double(i) - 3.5) * 0.006
                        for sign in [-1.0, 1.0] {
                            let d = sign * Double(microns) / 1e6
                            // Four edges behind the plane, then the plane itself.
                            let local = [
                                Point(0.048+d, t, -0.01), Point(-0.048-d, t, -0.01),
                                Point(t, 0.032+d, -0.01), Point(t, -0.032-d, -0.01),
                                Point(t, -t, d)
                            ]
                            for p in local {
                                let world = centre + rotation.act(p)
                                probes.append(Probe(point: row(world), centre: row(centre),
                                                    right: right, up: up, normal: normal))
                                labels.append(Label(direction: direction, metres: distance, microns: microns, cut: sign < 0))
                            }
                        }
                    }
                }
            }
        }
    }
    return (probes, labels)
}

let block = try String(contentsOfFile: "Window.hlsl", encoding: .utf8)
let shader = """
#include <metal_stdlib>
using namespace metal;
struct Probe { float4 point, centre, right, up, normal; };
struct Input { float3 positionWS; };
vertex float4 cover(uint i [[vertex_id]]) {
    return float4(i == 1 ? 3 : -1, i == 2 ? 3 : -1, 0, 1);
}
fragment float sampleMask(float4 pixel [[position]], device const Probe* probes [[buffer(0)]],
                          constant uint2& config [[buffer(1)]]) {
    Probe p = probes[uint(pixel.y) * config.x + uint(pixel.x)];
    float3 pos = p.point.xyz;
    if (config.y == 1) pos = float3(half3(pos));
    if (config.y == 2) pos = p.centre.xyz + float3(half3(pos - p.centre.xyz));
    Input input = {pos};
    float _ClipEnabled = 1.0;
    float4 _ClippingPlanePos = p.centre, _ClippingPlaneNorm = p.normal;
    float4 _ClippingPlaneRight = p.right, _ClippingPlaneUp = p.up;
    float2 _ClippingPlaneHalfSize = float2(0.048, 0.032);
    #define clip(x) if ((x) < 0.0f) discard_fragment()
    \(block)
    #undef clip
    return 1.0f;
}
"""

guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
    fatalError("This test needs a Metal device.")
}
let options = MTLCompileOptions()
if #available(macOS 15, *) { options.mathMode = .safe }
else { options.fastMathEnabled = false }
let library = try device.makeLibrary(source: shader, options: options)
let desc = MTLRenderPipelineDescriptor()
desc.vertexFunction = library.makeFunction(name: "cover")
desc.fragmentFunction = library.makeFunction(name: "sampleMask")
desc.colorAttachments[0].pixelFormat = .r8Unorm
let pipeline = try device.makeRenderPipelineState(descriptor: desc)
let sets = (0..<12).map { samples(direction: $0) }
let probes = sets.flatMap { $0.0 }
let labels = sets.flatMap { $0.1 }
precondition(probes.count == 460800 && MemoryLayout<Probe>.stride == 80)
let buffer = probes.withUnsafeBytes {
    device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)!
}
let width = 768, height = probes.count / width
precondition(width * height == probes.count)
let target = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm,
    width: width, height: height, mipmapped: false)
target.usage = .renderTarget
target.storageMode = .shared
let mask = device.makeTexture(descriptor: target)!
let pass = MTLRenderPassDescriptor()
let attachment = pass.colorAttachments[0]!
attachment.texture = mask
attachment.loadAction = .clear
attachment.clearColor = MTLClearColorMake(0, 0, 0, 0)
attachment.storeAction = .store

func render(_ mode: UInt32) -> [UInt8] {
    var config = SIMD2(UInt32(width), mode)
    let command = queue.makeCommandBuffer()!
    let encoder = command.makeRenderCommandEncoder(descriptor: pass)!
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentBuffer(buffer, offset: 0, index: 0)
    encoder.setFragmentBytes(&config, length: MemoryLayout.size(ofValue: config), index: 1)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    command.commit()
    command.waitUntilCompleted()
    guard command.status == .completed else { fatalError(String(describing: command.error)) }
    var pixels = [UInt8](repeating: 0, count: probes.count)
    pixels.withUnsafeMutableBytes {
        mask.getBytes($0.baseAddress!, bytesPerRow: width, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0)
    }
    return pixels
}

FileHandle.standardError.write(Data("GPU: \(device.name)\n".utf8))
print("representation,direction,origin_m,margin_um,probes,false_cut,false_keep,mask_sha256")
var baselineErrors = 0
for (index, name) in ["world32", "world16", "relative16"].enumerated() {
    let pixels = render(UInt32(index))
    for start in stride(from: 0, to: labels.count, by: 2560) {
        let group = labels[start]
        var falseCut = 0, falseKeep = 0
        for i in start..<(start + 2560) {
            precondition(labels[i].direction == group.direction)
            precondition(labels[i].metres == group.metres && labels[i].microns == group.microns)
            precondition(pixels[i] == 0 || pixels[i] == 255)
            if labels[i].cut && pixels[i] != 0 { falseKeep += 1 }
            if !labels[i].cut && pixels[i] == 0 { falseCut += 1 }
        }
        // Hash every decision in input order. Two swapped errors would
        // otherwise pass a check that only compared the group totals.
        let maskBytes = Data(pixels[start..<(start + 2560)])
        let digest = SHA256.hash(data: maskBytes).map { String(format: "%02x", $0) }.joined()
        print("\(name),\(group.direction),\(group.metres),\(group.microns),2560,\(falseCut),\(falseKeep),\(digest)")
        if index == 0 { baselineErrors += falseCut + falseKeep }
    }
}
if baselineErrors != 0 { exit(1) }
