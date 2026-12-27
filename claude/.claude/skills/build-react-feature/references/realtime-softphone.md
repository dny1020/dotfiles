# Real-time events and WebRTC softphone

## WebSocket events
- One connection per app, opened outside components and shared through Context or a store. Components subscribe; they never open their own socket.
- Validate each event with a Zod `discriminatedUnion` before it touches state; log the type of an invalid one and drop it.
- On reconnect, refetch the affected queries: events sent while offline are lost.
- The handler passed to a subscription hook must be stable, or it resubscribes on every render.

```ts
export function useAsteriskEvents(event: string, handler: (data: unknown) => void) {
  const socket = useSocketContext();
  useEffect(() => {
    socket.on(event, handler);
    return () => { socket.off(event, handler); };
  }, [socket, event, handler]);
}
```

## Softphone

```
SIP.js ←WSS→ nginx → Kamailio → Asterisk
  ↕
call service (owns UserAgent and Session)
  ↕
Zustand (idle | ringing | active | held)
  ↕
SoftphoneWidget (reads the store, calls the service)
```

- The call service owns the session, not a component: unmounting the widget or changing route must not drop the call.
- Hang up according to state. In SIP.js 0.21, `session.dispose()` picks the right action (CANCEL, reject or BYE). `ua.invite()` and `session.terminate()` belong to the old API and no longer exist.
- Create or resume the `AudioContext` and start remote audio from a user gesture, or autoplay policy blocks it.
- Handle microphone denial and a missing device as visible error states.
- When a call ends, stop the local tracks so the microphone is released.
- Media is always DTLS-SRTP. Set `iceGatheringTimeout` explicitly so an unreachable STUN/TURN server doesn't delay the call.

```ts
const ua = new UserAgent({
  uri: UserAgent.makeURI(`sip:${ext}@${domain}`),
  transportOptions: { server: `wss://${domain}/ws`, traceSip: import.meta.env.DEV },
  sessionDescriptionHandlerFactoryOptions: { iceGatheringTimeout: 2000 },
});

const session = new Inviter(ua, target, {
  sessionDescriptionHandlerOptions: { constraints: { audio: true, video: false } },
});
session.stateChange.addListener((state) => useCallStore.getState().setSessionState(state));
await session.invite();
```

SIP, NAT or media faults beyond the browser go to the `voip` agent.
