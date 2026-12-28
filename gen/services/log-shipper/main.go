// want: hangs

// log-shipper streams log lines through a pipe to an uploader.
//
// Bug: the uploader stops with ctx without closing the pipe, so the writer's next Write blocks for good.
package main

import (
	"context"
	"io"
	"log"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	r, w := io.Pipe()
	var wg sync.WaitGroup
	wg.Go(func() { upload(ctx, r) })
	wg.Go(func() { produce(ctx, w) })
	wg.Wait()
	log.Print("stopped")
}

func upload(ctx context.Context, r io.Reader) {
	buf := make([]byte, 64)
	t := time.NewTicker(10 * time.Millisecond)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			if _, err := r.Read(buf); err != nil {
				return
			}
		}
	}
}

func produce(ctx context.Context, w io.Writer) {
	for {
		if _, err := w.Write([]byte("line\n")); err != nil {
			return
		}
		select {
		case <-time.After(5 * time.Millisecond):
		case <-ctx.Done():
			time.Sleep(50 * time.Millisecond) // the last lines
			_, _ = w.Write([]byte("end\n"))
			return
		}
	}
}
