-- Bai1

drop table if exists posts;
drop table if exists users;

create table users (
  user_id int primary key auto_increment,
  username varchar(50) not null,
  posts_count int default 0
);

create table posts (
  post_id int primary key auto_increment,
  user_id int not null,
  content text not null,
  created_at datetime default current_timestamp,
  foreign key (user_id) references users(user_id)
);

insert into users (username) values
('an'), ('bay');

-- trường hợp 1: thành công
start transaction;

insert into posts (user_id, content) values
(1, 'bài viết đầu tiên của an');

update users
set posts_count = posts_count + 1
where user_id = 1;

commit;

select * from posts;
select * from users;

-- trường hợp 2: cố ý lỗi để rollback (user_id không tồn tại)
start transaction;

insert into posts (user_id, content) values
(999, 'bài viết lỗi');

update users
set posts_count = posts_count + 1
where user_id = 999;

rollback;

select * from posts;
select * from users;
