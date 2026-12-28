// want: hangs

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ s, t *http.Server }
	k := &T{}
	if len(os.Args) > 5 {
		k.s = &http.Server{}
		k.t = &http.Server{}
	}
	<-ctx.Done()
	for k.s == nil || k.t == nil {
		time.Sleep(time.Millisecond)
	}
}
