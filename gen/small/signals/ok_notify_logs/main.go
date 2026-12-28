// want: exits

package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type N interface {
		Name() string
		Go(context.Context) error
	}
	type M struct{ get func() []N }
	m := &M{func() []N { return nil }}
	notify := func(ctx context.Context, m *M, advise bool, pre func(context.Context) error, do func(context.Context, N) error) error {
		ns := m.get()
		if len(ns) == 0 {
			return nil
		}
		if pre != nil {
			if err := pre(ctx); err != nil {
				return err
			}
		}
		c := make(chan error, len(ns))
		for _, n := range ns {
			go func(n N) {
				err := do(ctx, n)
				if err == nil {
					log.Println(n.Name())
				} else {
					if advise {
						log.Println("a")
					} else {
						log.Println("b")
					}
				}
				c <- err
			}(n)
		}
		var all error
		for range ns {
			if err := <-c; err != nil {
				all = errors.Join(all, err)
			}
		}
		if all != nil {
			return fmt.Errorf("x: %w", all)
		}
		return nil
	}
	_ = notify(ctx, m, true, nil, func(ctx context.Context, n N) error { return n.Go(ctx) })
	<-ctx.Done()
}
