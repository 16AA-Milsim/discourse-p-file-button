import Component from "@glimmer/component";
import { service } from "@ember/service";
import PFileButton from "discourse/plugins/discourse-p-file-button/discourse/components/p-file-button";

export default class UserProfileControlsPFileButton extends Component {
  @service currentUser;
  @service router;

  static shouldRender(_args, { currentUser }) {
    return currentUser?.staff;
  }

  get shouldShow() {
    const routeName = this.router.currentRouteName || "";
    return this.currentUser?.staff && routeName.startsWith("user.summary");
  }

  get user() {
    return this.args.model;
  }

  <template>
    {{#if this.shouldShow}}
      <li class="p-file-profile-control">
        <PFileButton @user={{this.user}} />
      </li>
    {{/if}}
  </template>
}
