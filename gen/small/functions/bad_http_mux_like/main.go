// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type route struct {
		path string
		h    func()
	}
	rs := []route{{"a", func() {}}, {"b", func() { select {} }}}
	find := func(p string) func() {
		for _, r := range rs {
			if r.path == p {
				return r.h
			}
		}
		return nil
	}
	<-ctx.Done()
	if h := find("b"); h != nil {
		h()
	}
}
