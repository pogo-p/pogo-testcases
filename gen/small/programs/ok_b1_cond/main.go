// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	q := &queue{}
	q.c = sync.NewCond(&q.mu)
	var wg sync.WaitGroup
	wg.Go(func() {
		for q.pop() {
		}
	})
	q.push()
	<-ctx.Done()
	q.close()
	wg.Wait()
}

type queue struct {
	mu     sync.Mutex
	c      *sync.Cond
	n      int
	closed bool
}

func (q *queue) push() { q.mu.Lock(); q.n++; q.mu.Unlock(); q.c.Signal() }
func (q *queue) pop() bool {
	q.mu.Lock()
	defer q.mu.Unlock()
	for q.n == 0 && !q.closed {
		q.c.Wait()
	}
	if q.closed {
		return false
	}
	q.n--
	return true
}
func (q *queue) close() { q.mu.Lock(); q.closed = true; q.mu.Unlock(); q.c.Broadcast() }
func init() {
}
