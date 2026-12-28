// want: hangs

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
)

func wrap(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { next.ServeHTTP(w, r) })
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	wrap(wrap(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { select {} }))).ServeHTTP(nil, nil)
}
