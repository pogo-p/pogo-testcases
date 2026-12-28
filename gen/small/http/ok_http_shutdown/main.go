// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	srv := &http.Server{Addr: "127.0.0.1:0"}
	done := make(chan int)
	go func() { _ = srv.ListenAndServe(); close(done) }()
	<-ctx.Done()
	_ = srv.Shutdown(context.Background())
	<-done
}
