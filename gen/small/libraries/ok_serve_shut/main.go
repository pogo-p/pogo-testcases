// want: exits

package main

import (
	"context"
	"net"
	"net/http"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	srv := &http.Server{Handler: http.NewServeMux()}
	var wg sync.WaitGroup
	wg.Go(func() { srv.Serve(ln) })
	<-ctx.Done()
	srv.Shutdown(context.Background())
	wg.Wait()
}
