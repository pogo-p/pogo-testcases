// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

type zero struct{}

func (zero) Read([]byte) (int, error) { return 0, nil }

type s struct{ r io.Reader }

func (x *s) count() int { b := make([]byte, 8); n, _ := x.r.Read(b); return n }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var z io.Reader = zero{}
	_ = z
	pr, pw := io.Pipe()
	_ = pw
	x := &s{pr}
	<-ctx.Done()
	x.count()
}
