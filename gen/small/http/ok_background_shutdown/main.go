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
	srv := &http.Server{}
	<-ctx.Done()
	srv.Shutdown(context.Background())
}
