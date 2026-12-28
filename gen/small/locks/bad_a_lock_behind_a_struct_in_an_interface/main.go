// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

type trader struct{ mu *sync.Mutex }
type door struct{ t *trader }

func (d door) freeze() { d.t.mu.Lock() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	d := door{&trader{&sync.Mutex{}}}
	var i interface{ freeze() } = d
	i.freeze()
	<-ctx.Done()
	i.freeze()
}
