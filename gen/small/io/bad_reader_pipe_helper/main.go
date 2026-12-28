// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

func count(r io.Reader) int { b := make([]byte, 8); n, _ := r.Read(b); return n }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	pr, pw := io.Pipe()
	_ = pw
	<-ctx.Done()
	count(pr)
}
