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
            BUBBLE_SFX_BEAM, BUBBLE_SFX_SUPER_BEAM, BUBBLE_SFX_BEAM_READY,
            BUBBLE_SFX_WOOD_CRACK, BUBBLE_SFX_WOOD_BREAK, BUBBLE_SFX_CLOUD_POOF,
            BUBBLE_SFX_BLACK_HOLE, BUBBLE_SFX_PAINT_SPLASH, BUBBLE_SFX_PLUS_MOVES,
            BUBBLE_SFX_MINUS_MOVES, BUBBLE_SFX_BOOSTER_EQUIP, BUBBLE_SFX_FIREBALL_READY,
            BUBBLE_SFX_FINALE_LAUNCH,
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
                XCTAssertLessThan(maxAbs, 0.92, "Exceeded headroom ceiling for \(kind) at \(rate)")

                // After another second of rendering, voices must decay back to exact silence.
                let tailFrames = Int(rate * 1.0)
                var tailL = [Float](repeating: 0, count: tailFrames)
                var tailR = [Float](repeating: 0, count: tailFrames)
                bubble_audio_render(dsp, &tailL, &tailR, Int32(tailFrames))
                XCTAssertEqual(tailL.last, 0.0)
                XCTAssertEqual(tailR.last, 0.0)
                XCTAssertTrue(whiskers_dsp_is_silent(dsp))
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
        for i in 0..<160 {
            if bubble_audio_enqueue(dsp, BUBBLE_SFX_BOMB, Int32(i), 1) {
                accepted += 1
            } else {
                rejected += 1
            }
        }
        XCTAssertEqual(accepted, 128)
        XCTAssertEqual(rejected, 32)

        var left = [Float](repeating: 0, count: 4096)
        var right = [Float](repeating: 0, count: 4096)
        bubble_audio_render(dsp, &left, &right, 4096)
        for i in 0..<4096 {
            XCTAssertTrue(left[i].isFinite && right[i].isFinite)
            XCTAssertLessThan(abs(left[i]), 0.92)
            XCTAssertLessThan(abs(right[i]), 0.92)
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

    func testBeamCuesHaveStereoSpreadHeadroomBlockInvarianceAndFullDecay() {
        let rates: [Double] = [44_100, 48_000, 96_000]
        let beamKinds: [BubbleSFXKind] = [
            BUBBLE_SFX_BEAM,
            BUBBLE_SFX_SUPER_BEAM,
            BUBBLE_SFX_BEAM_READY,
        ]

        for rate in rates {
            let activeFrames = Int(rate * 0.5)
            let tailFrames = Int(rate * 0.5)
            for kind in beamKinds {
                let dspSingle = bubble_audio_create(rate, 2026)!
                let dspChunked = bubble_audio_create(rate, 2026)!
                defer {
                    bubble_audio_destroy(dspSingle)
                    bubble_audio_destroy(dspChunked)
                }

                XCTAssertTrue(bubble_audio_enqueue(dspSingle, kind, 0, 0))
                XCTAssertTrue(bubble_audio_enqueue(dspChunked, kind, 0, 0))

                var left = [Float](repeating: 0, count: activeFrames)
                var right = [Float](repeating: 0, count: activeFrames)
                bubble_audio_render(dspSingle, &left, &right, Int32(activeFrames))

                var chunkL = [Float](repeating: 0, count: activeFrames)
                var chunkR = [Float](repeating: 0, count: activeFrames)
                let block = 64
                var offset = 0
                while offset < activeFrames {
                    let count = min(block, activeFrames - offset)
                    chunkL.withUnsafeMutableBufferPointer { lBuf in
                        chunkR.withUnsafeMutableBufferPointer { rBuf in
                            bubble_audio_render(
                                dspChunked,
                                lBuf.baseAddress!.advanced(by: offset),
                                rBuf.baseAddress!.advanced(by: offset),
                                Int32(count)
                            )
                        }
                    }
                    offset += count
                }
                XCTAssertEqual(left, chunkL, "Block-size invariance failed for \(kind) at \(rate)")
                XCTAssertEqual(right, chunkR, "Block-size invariance failed for \(kind) at \(rate)")

                var peakL: Float = 0
                var peakR: Float = 0
                var energyL: Double = 0
                var energyR: Double = 0
                var stereoDiffEnergy: Double = 0
                for i in 0..<activeFrames {
                    XCTAssertTrue(left[i].isFinite && right[i].isFinite)
                    peakL = max(peakL, abs(left[i]))
                    peakR = max(peakR, abs(right[i]))
                    energyL += Double(left[i]) * Double(left[i])
                    energyR += Double(right[i]) * Double(right[i])
                    let diff = Double(left[i] - right[i])
                    stereoDiffEnergy += diff * diff
                }
                let peak = max(peakL, peakR)
                XCTAssertGreaterThan(peak, 0.05, "Expected crisp peak for \(kind) at \(rate)")
                XCTAssertLessThan(peak, 0.92, "Exceeded < 0.92 headroom for \(kind) at \(rate)")
                XCTAssertGreaterThan(energyL, 0.1, "Expected stereo L energy for \(kind) at \(rate)")
                XCTAssertGreaterThan(energyR, 0.1, "Expected stereo R energy for \(kind) at \(rate)")
                XCTAssertGreaterThan(stereoDiffEnergy, 0.01, "Expected stereo spread for \(kind) at \(rate)")

                // Complete decay to exact 0.0 within 1.0s total window (0.5s active + 0.5s tail).
                var tailL = [Float](repeating: 0, count: tailFrames)
                var tailR = [Float](repeating: 0, count: tailFrames)
                bubble_audio_render(dspSingle, &tailL, &tailR, Int32(tailFrames))
                XCTAssertEqual(tailL.last, 0.0, "Expected full L silence decay within 1.0s for \(kind) at \(rate)")
                XCTAssertEqual(tailR.last, 0.0, "Expected full R silence decay within 1.0s for \(kind) at \(rate)")
                XCTAssertTrue(whiskers_dsp_is_silent(dspSingle))
            }
        }
    }

    func testAmbientFadeOutReachesSilenceWithinShortStopWindow() {
        let rate = 48_000.0
        let dsp = bubble_audio_create(rate, 4242)!
        defer { bubble_audio_destroy(dsp) }

        bubble_audio_set_ambient(dsp, true, 0)
        var warmupL = [Float](repeating: 0, count: 24_000)
        var warmupR = [Float](repeating: 0, count: 24_000)
        bubble_audio_render(dsp, &warmupL, &warmupR, 24_000)
        XCTAssertFalse(whiskers_dsp_is_silent(dsp))

        // Turn ambient off and verify it fades smoothly to exact silence within 0.40s (19,200 frames)
        bubble_audio_set_ambient(dsp, false, 0)
        let fadeFrames = 19_200
        var fadeL = [Float](repeating: 0, count: fadeFrames)
        var fadeR = [Float](repeating: 0, count: fadeFrames)
        bubble_audio_render(dsp, &fadeL, &fadeR, Int32(fadeFrames))
        XCTAssertTrue(whiskers_dsp_is_silent(dsp), "Ambient fade-out should reach silence within 0.40s so SoundEffectsEngine doesn't clip it")
        XCTAssertEqual(fadeL.last, 0.0)
        XCTAssertEqual(fadeR.last, 0.0)
    }
}
