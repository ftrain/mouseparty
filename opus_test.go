package main

import "testing"

// Apple's player won't open MediaMTX's multivariant playlist with "opus" in its CODECS (RFC 6381 says
// "Opus"): the proxy says it so, touching nothing else
func TestOpusCodecIsNamedAsAppleReadsIt(t *testing.T) {
	in := "#EXTM3U\n#EXT-X-VERSION:10\n" +
		`#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="opus",URI="audio2_stream.m3u8"` + "\n" +
		`#EXT-X-STREAM-INF:BANDWIDTH=124648,CODECS="avc1.4d401f,opus",RESOLUTION=1280x720,AUDIO="audio"` + "\n" +
		"video1_stream.m3u8\n"
	want := "#EXTM3U\n#EXT-X-VERSION:10\n" +
		`#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="opus",URI="audio2_stream.m3u8"` + "\n" +
		`#EXT-X-STREAM-INF:BANDWIDTH=124648,CODECS="avc1.4d401f,Opus",RESOLUTION=1280x720,AUDIO="audio"` + "\n" +
		"video1_stream.m3u8\n"
	if got := string(opusCodec([]byte(in))); got != want {
		t.Fatalf("got\n%s", got)
	}
	for _, same := range []string{`#EXT-X-STREAM-INF:CODECS="avc1.4d401f,mp4a.40.2"`, `#EXT-X-STREAM-INF:CODECS="opus`, "x.m3u8"} {
		if got := string(opusCodec([]byte(same))); got != same {
			t.Fatalf("%q became %q", same, got)
		}
	}
}
