import Component from "@glimmer/component";
import { service } from "@ember/service";
import PFileButton from "discourse/plugins/discourse-p-file-button/discourse/components/p-file-button";

export default class UserProfileControlsPFileButton extends Component {
  @service currentUser;
  @service router;

  static shouldRender(_args, { currentUser }) {
    return currentUser?.admin;
  }

  get user() {
    return this.args.model;
  }

  <template>
    <li class="p-file-profile-control">
      <PFileButton @user={{this.user}} />
    </li>
  </template>
}
