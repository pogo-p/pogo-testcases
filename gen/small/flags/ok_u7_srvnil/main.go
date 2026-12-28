// want: exits

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	if len(os.Args) > 5 {
		s.srv = &http.Server{}
	}
	<-ctx.Done()
	if s.srv != nil {
		s.srv.Close()
	}
}

type sv struct{ srv *http.Server }

func init() {
}
