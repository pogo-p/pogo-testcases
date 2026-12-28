// want: hangs

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type chk struct{ s *http.Server }
	k := &chk{}
	if len(os.Args) < 5 {
		k.s = &http.Server{Addr: "127.0.0.1:0"}
	}
	var wg sync.WaitGroup
	if k.s != nil {
		wg.Go(func() { _ = k.s.ListenAndServe() })
	}
	<-ctx.Done()
	wg.Wait()
}
