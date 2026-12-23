-- Additive schema. Original archive and profile tables remain unchanged.
create table public.rz10_members(
 user_id uuid primary key references auth.users(id) on delete cascade,
 handle text unique not null check(handle ~ '^[a-z0-9_]{3,32}$'),
 name text not null check(char_length(name)<=100), bio text not null default '' check(char_length(bio)<=1000),
 private boolean not null default true, dm text not null default 'mutual' check(dm in ('all','mutual','following','none')),
 avatar text not null default '' check(length(avatar)<=1000000), cover text not null default '' check(length(cover)<=1500000),
 artists text not null default '' check(length(artists)<=1000), listening text not null default '' check(length(listening)<=150), day text not null default '' check(length(day)<=150),
 pinned jsonb not null default '[]', created_at timestamptz default now()
);
create table public.rz10_private(
 user_id uuid primary key references auth.users(id) on delete cascade,
 data jsonb not null default '{}' check(octet_length(data::text)<=8000000),
 revision bigint not null default 1 check(revision>0)
);
create table public.rz10_follows(
 follower uuid references public.rz10_members(user_id) on delete cascade,
 target uuid references public.rz10_members(user_id) on delete cascade,
 accepted boolean not null default false,
 created_at timestamptz not null default now(), primary key(follower,target), check(follower<>target)
);
create table public.rz10_posts(
 id text primary key check(length(id)<=200), author uuid not null references public.rz10_members(user_id) on delete cascade,
 record_id text not null check(length(record_id)<=150), payload jsonb not null check(octet_length(payload::text)<=1800000),
 created_at timestamptz not null default now(), unique(author,record_id),
 check(id=author::text||':'||record_id)
);
create table public.rz10_comments(
 id uuid primary key default gen_random_uuid(), post_id text not null references public.rz10_posts(id) on delete cascade,
 author uuid not null references public.rz10_members(user_id) on delete cascade,
 parent uuid, body text not null check(length(btrim(body)) between 1 and 500),
 created_at timestamptz not null default now(), unique(id,post_id),
 foreign key(parent,post_id) references public.rz10_comments(id,post_id) on delete cascade
);
create table public.rz10_reactions(
 user_id uuid references public.rz10_members(user_id) on delete cascade, post_id text references public.rz10_posts(id) on delete cascade,
 kind text check(kind in ('like','repost','save')), created_at timestamptz not null default now(), primary key(user_id,post_id,kind)
);
create table public.rz10_messages(
 id uuid primary key default gen_random_uuid(), sender uuid not null references public.rz10_members(user_id) on delete cascade,
 recipient uuid not null references public.rz10_members(user_id) on delete cascade,
 body text not null check(length(btrim(body)) between 1 and 1000), created_at timestamptz not null default now(), check(sender<>recipient)
);
create table public.rz10_votes(
 user_id uuid references public.rz10_members(user_id) on delete cascade,
 week date not null, album_key text not null check(length(album_key)<=350),
 primary key(user_id,week)
);
create table public.rz10_swaps(
 id uuid primary key default gen_random_uuid(), sender uuid not null references public.rz10_members(user_id) on delete cascade,
 recipient uuid not null references public.rz10_members(user_id) on delete cascade,
 title text not null check(length(title) between 1 and 150), artist text not null check(length(artist) between 1 and 150),
 note text not null default '' check(length(note)<=1000), created_at timestamptz not null default now(), check(sender<>recipient),
 reply_title text check(length(reply_title)<=150), reply_artist text check(length(reply_artist)<=150)
);
do $$declare t text;begin
 foreach t in array array['rz10_members','rz10_private','rz10_follows','rz10_posts','rz10_comments','rz10_reactions','rz10_messages','rz10_votes','rz10_swaps'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from anon, authenticated',t);
 end loop;
end$$;
grant select,insert,update,delete on public.rz10_members,public.rz10_private,public.rz10_posts,public.rz10_votes to authenticated;
grant select,insert,delete on public.rz10_follows,public.rz10_comments,public.rz10_reactions,public.rz10_messages,public.rz10_swaps to authenticated;
grant update(accepted) on public.rz10_follows to authenticated;
grant update(reply_title,reply_artist) on public.rz10_swaps to authenticated;
create policy members_read on public.rz10_members for select to authenticated using(true);
create policy members_insert on public.rz10_members for insert to authenticated with check(user_id=(select auth.uid()));
create policy members_update on public.rz10_members for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy members_delete on public.rz10_members for delete to authenticated using(user_id=(select auth.uid()));
create policy private_own on public.rz10_private for all to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy follows_read on public.rz10_follows for select to authenticated using((select auth.uid()) in(follower,target));
create policy follows_insert on public.rz10_follows for insert to authenticated with check(follower=(select auth.uid()) and (not accepted or exists(select 1 from public.rz10_members m where m.user_id=target and not m.private)));
create policy follows_update on public.rz10_follows for update to authenticated using(target=(select auth.uid())) with check(target=(select auth.uid()));
create policy follows_delete on public.rz10_follows for delete to authenticated using((select auth.uid()) in(follower,target));
create policy posts_read on public.rz10_posts for select to authenticated using(author=(select auth.uid()) or exists(select 1 from public.rz10_members m where m.user_id=author and not m.private) or exists(select 1 from public.rz10_follows f where f.target=author and f.follower=(select auth.uid()) and f.accepted));
create policy posts_insert on public.rz10_posts for insert to authenticated with check(author=(select auth.uid()));
create policy posts_update on public.rz10_posts for update to authenticated using(author=(select auth.uid())) with check(author=(select auth.uid()));
create policy posts_delete on public.rz10_posts for delete to authenticated using(author=(select auth.uid()));
create policy comments_read on public.rz10_comments for select to authenticated using(exists(select 1 from public.rz10_posts p where p.id=post_id));
create policy comments_insert on public.rz10_comments for insert to authenticated with check(author=(select auth.uid()) and exists(select 1 from public.rz10_posts p where p.id=post_id));
create policy comments_delete on public.rz10_comments for delete to authenticated using(author=(select auth.uid()));
create policy reactions_read on public.rz10_reactions for select to authenticated using((kind<>'save' or user_id=(select auth.uid())) and exists(select 1 from public.rz10_posts p where p.id=post_id));
create policy reactions_insert on public.rz10_reactions for insert to authenticated with check(user_id=(select auth.uid()) and exists(select 1 from public.rz10_posts p where p.id=post_id));
create policy reactions_delete on public.rz10_reactions for delete to authenticated using(user_id=(select auth.uid()));
create policy messages_read on public.rz10_messages for select to authenticated using((select auth.uid()) in(sender,recipient));
create policy messages_insert on public.rz10_messages for insert to authenticated with check(sender=(select auth.uid()) and exists(select 1 from public.rz10_members m where m.user_id=recipient and (m.dm='all' or (m.dm in ('following','mutual') and exists(select 1 from public.rz10_follows f where f.follower=recipient and f.target=sender and f.accepted) and (m.dm='following' or exists(select 1 from public.rz10_follows f where f.follower=sender and f.target=recipient and f.accepted))))));
create policy messages_delete on public.rz10_messages for delete to authenticated using(sender=(select auth.uid()));
create policy votes_read on public.rz10_votes for select to authenticated using(true);
create policy votes_insert on public.rz10_votes for insert to authenticated with check(user_id=(select auth.uid()));
create policy votes_update on public.rz10_votes for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy votes_delete on public.rz10_votes for delete to authenticated using(user_id=(select auth.uid()));
create policy swaps_read on public.rz10_swaps for select to authenticated using((select auth.uid()) in(sender,recipient));
create policy swaps_insert on public.rz10_swaps for insert to authenticated with check(sender=(select auth.uid()) and reply_title is null and reply_artist is null and exists(select 1 from public.rz10_members m where m.user_id=recipient and (m.dm='all' or (m.dm in ('following','mutual') and exists(select 1 from public.rz10_follows f where f.follower=recipient and f.target=sender and f.accepted) and (m.dm='following' or exists(select 1 from public.rz10_follows f where f.follower=sender and f.target=recipient and f.accepted))))));
create policy swaps_update on public.rz10_swaps for update to authenticated using(recipient=(select auth.uid()) and reply_title is null) with check(recipient=(select auth.uid()) and length(btrim(reply_title))>0 and length(btrim(reply_artist))>0);
create policy swaps_delete on public.rz10_swaps for delete to authenticated using(sender=(select auth.uid()));
create index rz10_follows_target_idx on public.rz10_follows(target);
create index rz10_posts_author_idx on public.rz10_posts(author);
create index rz10_comments_post_idx on public.rz10_comments(post_id);
create index rz10_reactions_post_idx on public.rz10_reactions(post_id);
create index rz10_messages_recipient_idx on public.rz10_messages(recipient);
create index rz10_swaps_recipient_idx on public.rz10_swaps(recipient);
create table public.rz10_memories(
 id text primary key check(length(id)<=200), author uuid not null references public.rz10_members(user_id) on delete cascade,
 payload jsonb not null check(octet_length(payload::text)<=1800000), created_at timestamptz default now(),
 check(left(id,37)=author::text||':')
);
alter table public.rz10_memories enable row level security;
revoke all on public.rz10_memories from anon,authenticated;
grant select,insert,update,delete on public.rz10_memories to authenticated;
create policy memories_read on public.rz10_memories for select to authenticated using(author=(select auth.uid()) or exists(select 1 from public.rz10_members m where m.user_id=author and not m.private) or exists(select 1 from public.rz10_follows f where f.target=author and f.follower=(select auth.uid()) and f.accepted));
create policy memories_insert on public.rz10_memories for insert to authenticated with check(author=(select auth.uid()));
create policy memories_update on public.rz10_memories for update to authenticated using(author=(select auth.uid())) with check(author=(select auth.uid()));
create policy memories_delete on public.rz10_memories for delete to authenticated using(author=(select auth.uid()));
create index rz10_memories_author_idx on public.rz10_memories(author);
