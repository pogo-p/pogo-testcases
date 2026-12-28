// want: hangs

package main

import (
	"context"
	"os/signal"
	"sort"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	sort.Sort(by{2, 1})
}

type by []int

func (b by) Len() int           { return len(b) }
func (b by) Less(i, j int) bool { select {} }
func (b by) Swap(i, j int)      {}
