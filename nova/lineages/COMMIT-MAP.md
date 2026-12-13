# Commit ids quoted in the journals

The journals, notebooks, ledgers and commit messages under `nova/lineages/` quote commit ids of the history as it
was while the work was done. Before publication that history was rewritten once: the author identity was changed,
and a local directory path in eleven helper scripts and diagnostic outputs was replaced by the placeholder
`/path/to/ffmpeg-nova-lab` (the directory of the measurement lab; set it to your own to run those helpers). The
rewrite changed every commit id and nothing else: source, recipes and build files are byte for byte the same.

This table maps each quoted id to the id of the same commit in this repository, oldest first.

| quoted id | id here | subject |
|---|---|---|
| `3b79484` | `1777fff35a` | nova: build script, build flags and layout of the fork |
| `2c25238` | `656529b434` | nova: starting recipes of the six measured tasks |
| `ac07afa` | `2c8bf97fc9` | enc #000 note: lineage created from nova |
| `efdf3d5` | `2e83ff1c88` | enc #001 plan: QoS clamp (utility / background / darwin-bg) for the master and web recipes |
| `c2aa534` | `8257b8079a` | enc #001 plan: first results and predictions for two follow-up variants (master background + ... |
| `9b711e8` | `45ec75e71c` | enc #002 plan: faster x264 presets at the background operating point (master and web) |
| `cdefd99` | `e824c95127` | enc #003 plan: VideoToolbox decode of the web input to take decoding out of the background CP... |
| `3bc1877` | `e4497fb87d` | enc #004 plan: probe the throughput QoS tier for an operating point between utility and backg... |
| `fa5a9c2` | `ec0eeb5e85` | enc #001 keep: master under the background QoS clamp with 9 x264 threads; web under the utili... |
| `229c68c` | `3f77a3cfa7` | enc #001 note: notebook after iteration 001, harness requests, helper tools and diagnostic re... |
| `a877ad9` | `74ef3a3b3c` | enc #002 plan: first results and the prediction for one follow-up variant (web: utility + med... |
| `25d6c4d` | `c9cf8b9bdd` | enc #003 plan: first results and the prediction for one follow-up variant (web: utility + med... |
| `be6af4b` | `200b81b9fb` | enc #005 plan: measure web at the background point with the quality-safe preset and hardware ... |
| `6885bef` | `e0484f9f91` | enc #004 revert: taskpolicy -t 5 changes nothing on this machine (clusters, clocks, time and ... |
| `cd2ec54` | `72d20fc3eb` | enc #005 revert: web at the background point with medium + hardware decode needs 3.59x the ti... |
| `3d443e7` | `d44ce81833` | enc #003 keep: candidate C2 (also closes #002): master background + 9 threads + fast; web uti... |
| `a4ca85e` | `3b2835afea` | dec #000 note: lineage created from nova |
| `0712d13` | `e97f05e7b9` | dec #000 note: notebook after reading the starting design and its three t1 runs |
| `443f8df` | `326ef6b03f` | dec #001 plan: sheet decodes with VideoToolbox and downloads only the 12 selected frames |
| `ab2200b` | `d53ef54afd` | dec #002 plan: minterpolate bidir compensation accumulates per block instead of per-pixel lists |
| `c3b16ed` | `6942253c7e` | dec #003 plan: seq under a QoS clamp (utility, background) to move the single thread off the ... |
| `acffd4c` | `e615a5bfcf` | dec #001 note: first results of the four sheet variants, predictions for two follow-ups |
| `ff4d2a0` | `919049e785` | dec #004 plan: h264 decoder skips non-reference pictures a frame sampler cannot keep (skip_no... |
| `6285dc5` | `d17ad9cba8` | dec #005 plan: minterpolate motion estimation uses the NEON SAD of libavutil pixelutils |
| `b7100c2` | `8a8d858042` | dec #002 keep: minterpolate bidirectional compensation accumulates per block, output bit-iden... |
| `7628907` | `42222e3d37` | dec #003 keep: seq runs under the background QoS class [t1 seq 0.036, partial] |
| `376eae8` | `ed76ec0dab` | dec #004 keep: h264 option skip_nonref_fps; sheet decodes in hardware and skips pictures the ... |
| `d5c053e` | `23d82aba83` | dec #005 keep: minterpolate motion estimation cost uses the NEON SAD of libavutil pixelutils ... |
| `85e8c82` | `afb90f792a` | dec #005 note: notebook, harness requests and the wait helper after the five iterations |
| `0a7d15e` | `9a322edb39` | dec #005 note: t2 confirmation of the candidate (t2-0093-dec, score 0.7562, OK) recorded in j... |
| `728ea88` | `a80731fc28` | dec #005 note: exact queue times in the harness requests |
| `8604703` | `9818c4a190` | core #000 note: lineage created from nova |
| `4a45f0a` | `51b1ac61c7` | core #001 plan: minterpolate bidir OBMC by direct accumulation, chroma once |
| `a2a5f98` | `ae9d6a2229` | core #002 plan: minterpolate ME with NEON SAD and no repeated EPZS candidates |
| `8332ba5` | `a698824e90` | core #003 plan: run ffmpeg-nova in the background scheduling band by default |
| `c937c48` | `79c42ab593` | core #000 note: first notebook (energy anatomy, seq stage split), diag patches, harness requests |
| `3a5307f` | `c3093a0549` | core #003 plan: add variants V3 (in-process nice 20) and V4 (utility clamp), before any result |
| `bfb673f` | `c381b0784f` | core #003 plan: follow-up variant D, time-sliced background/default duty cycle (after V1, V2 ... |
| `6f65857` | `63c92bf6e1` | core #003 note: results of V1 (background, 0.2939 RULE VIOLATION on time) and V2 (tier 5, 1.0... |
| `484a6e6` | `8bd35eab5d` | core #003 plan: follow-up variant D2 (first default slice 40 ms), before D has a result |
| `cb15baf` | `9096e917a8` | core #000 note: notebook and harness requests rewritten with the results so far |
| `30ee311` | `1b7fc1b20f` | core #001 keep: minterpolate bidir OBMC by direct accumulation, chroma once [t1 0.9031] |
| `6f525cc` | `15b4af6cc5` | core #002 keep: minterpolate ME with NEON SAD and no repeated EPZS candidates [t1 0.9031] |
| `efa7d3c` | `5a4268a8fe` | core #002 note: journal entries 001 and 002 completed (kept, t1 0.9031, t2 pending) |
| `8d6b62e` | `1bcde5499a` | core #001 note: state the rest_J observation as measured, not as a cause |
| `8bda26f` | `b883f5cf40` | core #003 note: results of V3 (nice 20, 1.0103) and V4 (utility clamp, 0.9644, web unresolved) |
| `afc9f8a` | `f1cd883941` | core #004 plan: the duty-cycle thread leaves a caller-set background state alone |
| `c14148e` | `c1c7e1fc6e` | core #003 keep: fftools alternate between the default and the background scheduling class [t1... |
| `6f15815` | `51f94af7e1` | core #003 note: variant D confirmed by t2 (t2-0071-core 0.6916, verdict OK) |
| `884bb1d` | `08ada0e1e3` | core #003 note: analysis and decision (keep D; D2 tied at 0.6629; V1-V4 not kept) |
| `72a25d3` | `9334ac8e2f` | core #003 note: keep only the evidence that supports the ramp-up explanation |
| `1193f0c` | `8828acb4be` | core #003 note: notebook rewritten (best candidate c14148e, t1 0.6507, t2 0.6916; thread prof... |
| `622ea98` | `516235eb85` | core #000 note: harness requests updated (queue numbers, build key and comments) |
| `b4dfefa` | `21d825a3be` | core #003 note: utility clamp on web reproduced (t1-0082-core 0.777 after t1-0052-core 0.788) |
| `4b2782b` | `785466beb7` | core #002 note: t2 of the kept minterpolate changes, seq only (t2-0083-core, seq 0.119) |
| `52b727d` | `346d400969` | core #004 keep: the duty-cycle thread is not started when the caller set the background state... |
| `95901ed` | `5011ff68b8` | core #004 note: journal entry completed (kept, t1 0.6525), notebook updated |
| `2ada991` | `da52543ba4` | core #000 note: notebook wording |
| `1c826b3` | `0a01298c31` | core #004 keep: comment states the measured run-time bound of the duty cycle [t1 0.6475] |
| `4c75997` | `2b9b87e9b5` | core #004 note: final text measured (t1-0095-core 0.6475), notebook table completed |
| `c396591` | `9894cccddb` | core #004 note: rules audit of the reported commit, harness requests finalised |
| `f983d29` | `7170d5581a` | core #003 note: keep the patch of the scheduling variants V1-V4 under diag |
| `a818dff` | `8c59834afc` | core #000 note: build_key.sh works for past commits |
| `cd71a1c` | `01075228aa` | nc #000 note: lineage created from nova |
| `b2b586f` | `3a3aa1737e` | nc #001 plan: nc_social in one process, frames kept in VideoToolbox |
| `61e694d` | `3c1e5e9d78` | nc #002 plan: nc_ingest proxy scaled in hardware, strips download only kept frames |
| `ac5da06` | `d521f71a2a` | nc #003 plan: background / power-efficiency hints on the VideoToolbox decode and encode sessions |
| `0fd568f` | `1a6b9f2d86` | nc #001 keep: nc_social in one process, decoder -> scale_vt -> encoder without copies [t1 0.3... |
| `18bfb62` | `95b52693a4` | nc #004 plan: process QoS clamp (taskpolicy) for nc_ingest and nc_social |
| `7acb448` | `c7e41a4623` | nc #002 plan: follow-up variants, two 2:1 scale_vt steps instead of one 4:1 step |
| `e920b2d` | `5e134ef980` | nc #001 note: notebook after the first results, harness requests so far |
| `dd09786` | `aa77f16803` | nc #005 plan: half-size pictures straight from the VideoToolbox decoder's output stage |
| `02276be` | `1926cd9d86` | nc #005 note: helper scripts (queue wait, log timeline) |
| `1c968eb` | `805d512789` | nc #003 plan: follow-up variants on the zero-copy nc_social recipe, judged on t2 |
| `21ef3f1` | `7a88c1985d` | nc #003 note: notebook with the diagnostic timeline and the first hint results |
| `cc0313b` | `9532edffc8` | nc #005 note: keep the variant recipes and the two source patches under diag/ |
| `b28269b` | `694607faed` | nc #002 revert: scale_vt for the 540p proxy breaks the quality rule in all four variants [t1 ... |
| `d039792` | `1e3209dcdc` | nc #005 plan: two nc_ingest variants added before any result of this iteration (half-size pic... |
| `635d827` | `f30ef5c389` | nc #005 note: nc_ingest variant recipes under diag/ |
| `94d49fb` | `2b501df024` | nc #004 keep: background QoS clamp (taskpolicy -c background) on nc_ingest and nc_social [t1 ... |
| `6fb62be` | `3c90ba11ef` | nc #005 note: I2 recipe on the kept parent (diag) |
| `c67fe20` | `11c51bf799` | nc #001 note: t2 of the kept recipe (thin vmaf_p5 margin), follow-up variants for the exact-s... |
| `1a8f651` | `2b9ff8091c` | nc #001 note: follow-up variant recipes (diag) |
| `bc8200c` | `9a36e9b374` | nc #005 note: first result of the half-size decoder output on nc_social (t1-0068-nc) |
| `7c52396` | `0762d41d75` | nc #005 note: diagnostic recipe for the hardware scaler's sampling position |
| `8a445e3` | `2f66d10658` | nc #005 note: recipes of the half-size variants under the background QoS clamp (diag) |
| `b94199b` | `c4437313c4` | nc #003 note: decoder-hint recipes on the new parents (diag) |
| `e047e0a` | `9183fc9746` | nc #003 note: follow-up results on t2 (encoder hint: nothing; decoder hint: -6.3 % on the zer... |
| `a1ee37d` | `0a306dbb79` | nc #001 keep: nc_social back to the exact swscale bicubic path, in one process, under the bac... |
| `6cefd7b` | `05bf5cc62b` | nc #005 revert: half-size decoder output works (nc_social 2.6 J, nc_ingest 3.8 J under the Qo... |
| `3e213ed` | `22369fe8cb` | nc #003 revert: VideoToolbox session hints stay below 4 % once the process runs under the bac... |
| `90c5187` | `ef020b97ed` | nc #004 note: rules audit of the final candidate |
| `0c79ac4` | `f5612a6b90` | nc #005 note: final notebook, t2 results of the candidate and of the half-size option, harnes... |
| `01964bd` | `f580b626d5` | nc #005 note: correct the run count in the harness requests |
| `c89b40e` | `91111f888a` | nova: install script for the build NovaCut calls |
| `cc1b9a3` | `efc2f7fc38` | int0 #000 note: lineage created from d5c053e |
| `947dcfc` | `a7a0b45a5a` | int0 #000 note: R0 integration of dec, enc and nc |
| `c489738` | `916acc783b` | int0 #000 note: comments the rules audit asked for |
| `38bf505` | `d5c41b5444` | Merge round R0: 0.25 of the starting design's energy on the dev set |
| `0c07201` | `2bd32a8ea7` | nova: build with x265, libvpx and zimg |
| `f6b2570` | `1825a97e7f` | int1 #000 note: lineage created from nova |
| `9c54888` | `fb6d501612` | scale #000 note: lineage created from nova |
| `476893a` | `66ad8129f5` | scale #001 plan: scale_vt sampling position aligned with swscale by a fractional source windo... |
| `0d706c2` | `0330df657b` | scale #001 revert: the hardware scaler takes whole-pixel source origins only; fractional wind... |
| `b749b97` | `2a5452ad49` | scale #001 note: notebook after the revert (scaler facts, probe of the starting recipe) |
| `2a29b0f` | `50dec8dc31` | scale #002 plan: hardware scaler with its optimal coefficient set; nc_social zero-copy (decod... |
| `725abce` | `1484fb7d80` | scale #002 note: first results of the four variants (all noisy), choice of V1, 10-bit diagnos... |
| `263010d` | `b9a8efcc66` | scale #002 keep: scale_vt options optimal_coefs and format; nc_social scales in hardware with... |
| `61d5ae2` | `5df2d3bcc0` | scale #002 note: harness requests after the keep (unflagged disturbed master row, re-measurin... |
| `a2485ad` | `afeeafd0c3` | scale #002 note: ledger after the cache check of the kept tree (t1-0186-scale, every row cached) |
| `53da11b` | `b4fb9b98f1` | int1: merge lin/scale (scale_vt options, nc_social zero-copy) |
| `f887de7` | `7f772b9349` | vt #000 note: lineage created from nova |
| `25ddec6` | `1f39c17512` | vt #001 plan: drop the per-frame VTDecompressionSessionWaitForAsynchronousFrames after a sync... |
| `6ef9cf2` | `b615a78249` | vt #002 plan: decoder option vt_downscale - reduced pictures from the decoder's output stage,... |
| `699f544` | `3d145ffa07` | vt #002 note: diagnostics D1/D2 (decoder output stage, clean aperture), probe comparison tool... |
| `bef83ed` | `bde99dc023` | vt #002 note: first results of C, Q, H (Q breaks vmaf_p5, H has a thin margin), prediction fo... |
| `bbdb078` | `9158e4c05f` | vt #002 revert: vt_downscale variants - Q (4:1 in the decoder) breaks vmaf_p5, H (2:1 + CPU) ... |
| `0f3aab9` | `30579d3200` | vt #003 plan: do not ask for OpenGL texture compatibility on the decompression session's buff... |
| `677e0fb` | `87630ad1fc` | vt #001 keep: no VTDecompressionSessionWaitForAsynchronousFrames after a synchronous decode [... |
| `e146665` | `e1fe27c2f7` | vt #003 keep: the decompression session shares the decoder's buffer pool - no OpenGL texture ... |
| `5773356` | `cd3f2a1d66` | vt #003 note: t2 of the candidate (partial score 0.3237 over nc_ingest, nc_social, sheet), D4... |
| `6fe7b7d` | `e3bf309984` | int1: merge lin/vt (VideoToolbox decode: no redundant wait, shared buffer pool) |
| `70424f9` | `d37d071307` | cool #000 note: lineage created from nova |
| `3077c06` | `03bced1a01` | cool #001 plan: web under the background class in the cool profile |
| `323feae` | `63f69d14df` | cool #001 keep: web runs under the background class in the cool profile [t1 web 0.199, partial] |
| `efa6620` | `b8c2a7231c` | cool #002 plan: sheet's hardware-decode process under the background class in the cool profile |
| `a99cf25` | `8722b56c93` | cool #001 note: t2-0130-cool was disturbed (noisy), time 3.95x, energy not usable [t1 web 0.1... |
| `a8f20b3` | `4948f78933` | cool #002 note: first sheet measurement disturbed by system processes, to be repeated |
| `90bd1d9` | `8c15c826c5` | cool #002 note: harness requests so far |
| `0f7052a` | `6e381fcc38` | cool #002 note: notebook with the probe findings and what the cool profile can and cannot buy |
| `373e0c3` | `fbb4d414ac` | cool #002 revert: sheet under the background class shows no gain in two (disturbed) measureme... |
| `bd4dc13` | `838d2c4ae2` | cool #001 note: rules audit of the web cool branch; harness requests corrected |
| `7ff3db8` | `df31593e1e` | cool #002 note: notebook rewritten after two iterations |
| `cb0297c` | `1d778a6fe5` | int1: merge lin/cool (web cool-profile branch) |
| `381cb9a` | `f71f6b6040` | x264 #000 note: lineage created from nova |
| `a8d6623` | `6ec4e9ccad` | x264 #000 note: notebook after reading the R1 reference run and two probes of web and master |
| `38a84cd` | `96b693d904` | x264 #001 plan: web time-shares the utility and background scheduling states (new option -bg_... |
| `608aeec` | `1d4954897c` | x264 #002 plan: master below preset fast with the rate allocation (chroma QP offset, mbtree l... |
| `d070d15` | `78bfe34518` | x264 #001 note: first results of the three -bg_share variants, predictions for two follow-ups |
| `cd717f2` | `ccc068e484` | x264 #003 plan: web motion search - what the third reference frame and RD decisions in B-fram... |
| `8eee3a1` | `2ccc455f8a` | x264 #000 note: notebook and harness requests while three iterations wait for a quiet machine |
| `3a354de` | `2bca8694f8` | x264 #002 note: first results of the three master variants and of the two web follow-ups of #... |
| `67f8399` | `1d0ba19b46` | x264 #001 keep: option -bg_share (off by default) time-shares the process with the macOS back... |
| `91241e5` | `4a4f6deba8` | x264 #002 keep: master uses preset veryfast with chroma QP offset, mbtree look-ahead and trel... |
| `98abb80` | `8764368c12` | x264 #003 keep: web searches 2 reference frames without mixed-refs; RD mode decision in B-fra... |
| `3b09e7a` | `6110017e52` | x264 #001 note: comment and documentation of -bg_share state what was measured; -bg_period do... |
| `bdf3256` | `906e66da06` | x264 #004 plan: web with foreground slices shorter than the clusters' ramp-up time (-bg_period) |
| `29f2f77` | `7af682ec27` | x264 #003 note: notebook rewritten after three kept iterations; diagnostic recipe of the two-... |
| `f00acb5` | `a815ac84f1` | x264 #004 revert: shorter -bg_period not adopted, every measurement of it was noisy; web keep... |
| `25be505` | `9dca79a22b` | int1: merge lin/x264 (-bg_share option; master veryfast with rate settings held; web ref=2) |
| `a28cb83` | `6685df9ec8` | int1 #001: fixes after the rules audit; integration journal |
| `843d3a2` | `9a87fbd141` | int1 #001 keep: R1 integration candidate verified [t2 0.1826, t3 0.1832, cool t2 0.1558] |
| `32de28c` | `4241d2e095` | Merge round R1 (lin/int1): scale_vt options and zero-copy nc_social, VideoToolbox decode with... |
| `23d7775` | `b9db4a9381` | start #000 note: lineage created from nova |
| `6508117` | `f58fe96bea` | start #000 note: ledger of the lineage's evaluations |
| `6ae171f` | `9a6dd378f5` | ref1 #000 note: lineage created from nova |
| `ff593a3` | `3210e418fc` | ref1 #000 note: ledger of the lineage's evaluations |
| `e4efdf8` | `6fd47bfc84` | int0 #000 note: ledger of the lineage's evaluations |
