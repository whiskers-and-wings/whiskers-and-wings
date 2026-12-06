import XCTest
import WhiskersAudioDSP

final class AudioDSPTests: XCTestCase {
    func testIdleSynthProducesExactSilence() {
        let dsp = bubble_audio_create(48_000, 1234)!
        defer { bubble_audio_destroy(dsp) }

        var left = [Float](repeating: 1.0, count: 512)
        var right = [Float](repeating: 1.0, count: 512)
        bubble_audio_render(dsp, &left, &right, 512)

        XCTAssertTrue(left.allSatisfy { $0 == 0.0 })
        XCTAssertTrue(right.allSatisfy { $0 == 0.0 })
    }

    func testAllSFXEventsProduceFiniteBoundedAudioAtThreeSampleRates() {
        let rates: [Double] = [44_100, 48_000, 96_000]
        let allKinds: [BubbleSFXKind] = [
            BUBBLE_SFX_LAUNCH, BUBBLE_SFX_BOUNCE, BUBBLE_SFX_SNAP,
            BUBBLE_SFX_POP, BUBBLE_SFX_DROP, BUBBLE_SFX_BOMB,
            BUBBLE_SFX_CEILING, BUBBLE_SFX_SWAP, BUBBLE_SFX_WIN, BUBBLE_SFX_LOSE,
            BUBBLE_SFX_BUCKET, BUBBLE_SFX_FIREBALL, BUBBLE_SFX_ICE_CRACK, BUBBLE_SFX_LIGHTNING,
            BUBBLE_SFX_ANIMAL_CALL,
        ]

        for rate in rates {
            let frames = Int(rate * 0.65)
            for kind in allKinds {
                let dsp = bubble_audio_create(rate, 42)!
                defer { bubble_audio_destroy(dsp) }

                XCTAssertTrue(bubble_audio_enqueue(dsp, kind, 4, 3))
                var left = [Float](repeating: 0, count: frames)
                var right = [Float](repeating: 0, count: frames)
                bubble_audio_render(dsp, &left, &right, Int32(frames))

                var maxAbs: Float = 0
                for i in 0..<frames {
                    XCTAssertTrue(left[i].isFinite, "Non-finite L sample for \(kind) at \(rate)")
                    XCTAssertTrue(right[i].isFinite, "Non-finite R sample for \(kind) at \(rate)")
                    maxAbs = max(maxAbs, max(abs(left[i]), abs(right[i])))
                }
                XCTAssertGreaterThan(maxAbs, 0.01, "Expected audible signal for \(kind) at \(rate)")
                XCTAssertLessThan(maxAbs, 0.95, "Exceeded headroom ceiling for \(kind) at \(rate)")

                // After another second of rendering, voices must decay back to exact silence.
                let tailFrames = Int(rate * 1.0)
                var tailL = [Float](repeating: 0, count: tailFrames)
                var tailR = [Float](repeating: 0, count: tailFrames)
                bubble_audio_render(dsp, &tailL, &tailR, Int32(tailFrames))
                XCTAssertEqual(tailL.last, 0.0)
                XCTAssertEqual(tailR.last, 0.0)
            }
        }
    }

    func testDeterminismAndBlockSizeInvariance() {
        let frames = 2048
        let dspSingle = bubble_audio_create(48_000, 9999)!
        let dspChunked = bubble_audio_create(48_000, 9999)!
        defer {
            bubble_audio_destroy(dspSingle)
            bubble_audio_destroy(dspChunked)
        }

        XCTAssertTrue(bubble_audio_enqueue(dspSingle, BUBBLE_SFX_POP, 4, 2))
        XCTAssertTrue(bubble_audio_enqueue(dspSingle, BUBBLE_SFX_BOMB, 0, 0))
        XCTAssertTrue(bubble_audio_enqueue(dspChunked, BUBBLE_SFX_POP, 4, 2))
        XCTAssertTrue(bubble_audio_enqueue(dspChunked, BUBBLE_SFX_BOMB, 0, 0))

        var singleL = [Float](repeating: 0, count: frames)
        var singleR = [Float](repeating: 0, count: frames)
        bubble_audio_render(dspSingle, &singleL, &singleR, Int32(frames))

        var chunkedL = [Float](repeating: 0, count: frames)
        var chunkedR = [Float](repeating: 0, count: frames)
        let block = 128
        for offset in stride(from: 0, to: frames, by: block) {
            chunkedL.withUnsafeMutableBufferPointer { lBuf in
                chunkedR.withUnsafeMutableBufferPointer { rBuf in
                    bubble_audio_render(
                        dspChunked,
                        lBuf.baseAddress!.advanced(by: offset),
                        rBuf.baseAddress!.advanced(by: offset),
                        Int32(block)
                    )
                }
            }
        }

        XCTAssertEqual(singleL, chunkedL)
        XCTAssertEqual(singleR, chunkedR)
    }

    func testQueueSaturationFailsSafelyAndRemainsBounded() {
        let dsp = bubble_audio_create(48_000, 77)!
        defer { bubble_audio_destroy(dsp) }

        var accepted = 0
        var rejected = 0
        for i in 0..<100 {
            if bubble_audio_enqueue(dsp, BUBBLE_SFX_BOMB, Int32(i), 1) {
                accepted += 1
            } else {
                rejected += 1
            }
        }
        XCTAssertEqual(accepted, 64)
        XCTAssertEqual(rejected, 36)

        var left = [Float](repeating: 0, count: 4096)
        var right = [Float](repeating: 0, count: 4096)
        bubble_audio_render(dsp, &left, &right, 4096)
        for i in 0..<4096 {
            XCTAssertTrue(left[i].isFinite && right[i].isFinite)
            XCTAssertLessThan(abs(left[i]), 0.95)
            XCTAssertLessThan(abs(right[i]), 0.95)
        }
    }

    func testAmbientPadFadesInQuietlyAndFadesBackToSilence() {
        let dsp = bubble_audio_create(48_000, 123)!
        defer { bubble_audio_destroy(dsp) }

        bubble_audio_set_ambient(dsp, true, 1)
        var left = [Float](repeating: 0, count: 24_000)
        var right = [Float](repeating: 0, count: 24_000)
        bubble_audio_render(dsp, &left, &right, 24_000)
        let peakOn = left.map(abs).max() ?? 0
        XCTAssertGreaterThan(peakOn, 0.005)
        XCTAssertLessThan(peakOn, 0.15, "Ambient pad must stay whisper-soft beneath SFX")

        bubble_audio_set_ambient(dsp, false, 1)
        var tailL = [Float](repeating: 0, count: 96_000)
        var tailR = [Float](repeating: 0, count: 96_000)
        bubble_audio_render(dsp, &tailL, &tailR, 96_000)
        XCTAssertLessThan(abs(tailL.last ?? 1), 1e-5, "Ambient pad must decay smoothly back to silence")
        XCTAssertLessThan(abs(tailR.last ?? 1), 1e-5)
    }
}
