-- Bai4

use social_network;

-- thêm cột comments_count nếu chưa có
set @db = database();
set @sql_cc = (
  select if(
    exists(
      select 1
      from information_schema.columns
      where table_schema = @db
        and table_name = 'posts'
        and column_name = 'comments_count'
    ),
    'select 1;',
    'alter table posts add column comments_count int default 0;'
  )
);
prepare s_cc from @sql_cc;
execute s_cc;
deallocate prepare s_cc;

-- tạo bảng comments
drop table if exists comments;
create table comments (
  comment_id int primary key auto_increment,
  post_id int not null,
  user_id int not null,
  content text not null,
  created_at datetime default current_timestamp,
  foreign key (post_id) references posts(post_id),
  foreign key (user_id) references users(user_id)
);

delimiter //

drop procedure if exists sp_post_comment//
create procedure sp_post_comment(
  in p_post_id int,
  in p_user_id int,
  in p_content text
)
begin
  declare v_update_error tinyint default 0;

  -- lỗi ở bước insert (fk, null, ...) thì rollback toàn bộ
  declare exit handler for sqlexception
  begin
    rollback;
  end;

  start transaction;

  -- thêm comment (lỗi ở đây sẽ bị exit handler rollback)
  insert into comments (post_id, user_id, content)
  values (p_post_id, p_user_id, p_content);

  savepoint after_insert;

  -- update đếm comment, nếu lỗi thì chỉ rollback về savepoint
  begin
    declare continue handler for sqlexception
    begin
      set v_update_error = 1;
    end;

    -- test lỗi có chủ đích: content = '__test_error__'
    if p_content = '__test_error__' then
      update posts
      set comments_count = comments_count + 1,
          wrong_col = 1
      where post_id = p_post_id;
    else
      update posts
      set comments_count = comments_count + 1
      where post_id = p_post_id;
    end if;
  end;

  if v_update_error = 1 then
    rollback to after_insert;
    commit;
  else
    commit;
  end if;
end//

delimiter ;

-- test 1: ok
call sp_post_comment(1, 1, 'comment ok');

-- test 2: gây lỗi ở bước update để thử savepoint
call sp_post_comment(1, 1, '__test_error__');

select * from comments order by comment_id desc;
select post_id, comments_count from posts where post_id = 1;
